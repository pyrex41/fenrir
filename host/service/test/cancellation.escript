#!/usr/bin/env escript
%% Exercise the real worker, its host-owned transaction and a fresh SQLite
%% connection after supervisor restart. Assertions fail the campaign closed.
-mode(compile).
main([Image, Launcher, Out, Mode]) ->
    ok = logger:set_primary_config(level,emergency),
    fenrir_faults:init(),
    {Tokens, Bindings} = fenrir_authority:campaign_credentials(2),
    Db = filename:join(Out,"abrupt.db"),
    Sup = start(#{image=>Image,launcher=>Launcher,tenants=>2,submit_credentials=>Bindings,
                  console_dir=>Out,db=>Db}),
    T = maps:get(0,Tokens),
    case Mode of
        "halt" ->
            [0,0,0] = read_counts(Db),
            ok = fenrir_faults:arm(s4_after_commit,halt_node,1,filename:join(Out,"halt.txt")),
            _ = answer(submit(T,0)),
            error(returned_before_halt);
        "recover" ->
            Expected = [full(0),empty()],
            Expected = fenrir_store:snapshot(),
            Receipt = receipt(0),
            Receipt = answer(submit(T,0)),
            Expected = fenrir_store:snapshot(),
            stop(Sup),
            ok = file:write_file(filename:join(Out,"after-restart.json"),json:encode(Expected))
    end;
main([Image, Launcher, Out]) ->
    ok = logger:set_primary_config(level,emergency),
    fenrir_faults:init(),
    {Tokens, Bindings} = fenrir_authority:campaign_credentials(2),
    Config = #{image=>Image,launcher=>Launcher,tenants=>2,submit_credentials=>Bindings,console_dir=>Out},
    Cases = [before_dispatch,cancel_first,commit_first,overlap,owner_exit,reply_first,worker_kill,
             restart,changed,foreign,no_dedup,respond_before_commit],
    Rows = [scenario(Name,Tokens,Config#{db=>filename:join(Out,atom_to_list(Name)++".db")}) || Name <- Cases],
    ok = file:write_file(filename:join(Out,"results.json"),json:encode(
        #{contract=><<"fenrir-wait/1">>,otp=>list_to_binary(erlang:system_info(system_version)),cases=>Rows})).

start(Cfg) ->
    {ok,Sup} = fenrir_service_sup:start_link(Cfg),
    unlink(Sup),
    ok = supervisor:terminate_child(fenrir_worker_sup,w1),
    ok = supervisor:delete_child(fenrir_worker_sup,w1),
    {ok,_} = supervisor:start_child(fenrir_worker_sup,#{id=>w1,start=>{fenrir_port_reference,start_link,[w1]}}),
    #{journal_mode:=<<"wal">>,synchronous:=2,foreign_keys:=1} = fenrir_store:connection_settings(),
    0 = fenrir_wait:count(),
    Sup.

stop(Sup) -> gen_server:stop(Sup,shutdown,15000).

submit(T,D) ->
    H = fenrir_wait:open(),
    ok = fenrir_wait:dispatch(H,T,0,D,<<D>>),
    H.

answer(H) ->
    {Result,_} = fenrir_wait:await(H,30000),
    0 = fenrir_wait:count(),
    Result.

empty() -> [[],[],[],0].
full(T) -> [[[0,0]],[[0,0,<<"pending">>]],[[0,0,[T,0,0,0,0]]],1].
receipt(T) -> {accepted,[T,0,0,0,0]}.

%% Check a second connection while the first is suspended at a SQL boundary.
read_counts(Db) ->
    {ok,P} = fenrir_sqlite:open(Db),
    try
        {rows,[Counts]} = fenrir_sqlite:exec(P,
            "SELECT (SELECT count(*) FROM reports),(SELECT count(*) FROM jobs),(SELECT count(*) FROM request_keys)"),
        Counts
    after fenrir_sqlite:close(P) end.

await_cleanup(0) -> error(waiter_survived);
await_cleanup(N) ->
    case fenrir_wait:count() of
        0 -> ok;
        _ -> timer:sleep(5), await_cleanup(N-1)
    end.

arm(Point) ->
    Ref = make_ref(),
    ok = fenrir_faults:arm(Point,{hold,self()},1,Ref),
    Ref.

held(Ref) ->
    receive {held,_,Ref,Store} -> Store after 30000 -> error(missed_sql_boundary) end.

%% Duplicate the transport notification only after the original monitor
%% was consumed. A new route must never receive this obsolete outcome.
job_monitor({_,Ref,_}) ->
    {Routes,_} = sys:get_state(fenrir_wait),
    {_,_,Job} = maps:get(Ref,Routes),
    true = is_reference(Job),
    Job.

first(before_dispatch,T,Db) ->
    H = fenrir_wait:open(),
    Parent = self(),
    spawn(fun()-> Parent ! {other_cancel,fenrir_wait:cancel(H)} end),
    receive {other_cancel,refused} -> ok after 5000 -> error(wrong_owner) end,
    cancelled = fenrir_wait:cancel(H),
    case fenrir_wait:count() of 0 -> ok; _ -> error(cancellation_leaked_route) end,
    refused = fenrir_wait:dispatch(H,T,0,0,<<0>>),
    [0,0,0] = read_counts(Db);
first(owner_exit,T,Db) ->
    Ref = arm(s3_before_commit),
    Parent = self(),
    {Child,M} = spawn_monitor(fun() ->
        _ = submit(T,0), Parent ! ready,
        receive finish -> ok after 30000 -> error(parent_timeout) end
    end),
    receive ready -> ok after 30000 -> error(missing_owner) end,
    Store = held(Ref),
    Counts = [0,0,0] = read_counts(Db),
    Child ! finish,
    receive {'DOWN',M,process,Child,normal} -> ok after 5000 -> error(owner_alive) end,
    ok = await_cleanup(200),
    Store ! {release,Ref},
    Counts;
first(Name,T,Db) ->
    Point = case Name of cancel_first -> s3_before_commit; _ -> s4_after_commit end,
    Ref = arm(Point),
    H = submit(T,0),
    Store = held(Ref),
    refused = fenrir_wait:dispatch(H,T,0,0,<<0>>),
    Counts = read_counts(Db),
    case Name of cancel_first -> [0,0,0] = Counts; _ -> [1,1,1] = Counts end,
    timeout = fenrir_wait:await(H,0),
    1 = fenrir_wait:count(),
    Job = job_monitor(H),
    case Name of
        A when A =:= cancel_first; A =:= commit_first ->
            cancelled = fenrir_wait:cancel(H),
            0 = fenrir_wait:count(),
            Store ! {release,Ref};
        overlap ->
            cancelled = fenrir_wait:cancel(H),
            Retry = submit(T,0),
            whereis(fenrir_wait) ! {'DOWN',Job,process,self(),{completed,{spurious,#{}}}},
            1 = fenrir_wait:count(),
            timeout = fenrir_wait:await(Retry,0),
            Store ! {release,Ref},
            Expected = receipt(0),
            Expected = answer(Retry);
        reply_first ->
            Store ! {release,Ref},
            Expected = receipt(0),
            Expected = answer(H),
            settled = fenrir_wait:cancel(H);
        worker_kill ->
            Worker = whereis(w1),
            exit(Worker,kill),
            indeterminate = answer(H),
            Store ! {release,Ref};
        _ ->
            %% Lose the waiting server between durable commit and response.
            %% Its owner must see uncertainty even if the worker later returns.
            exit(whereis(fenrir_wait),kill),
            {indeterminate,#{}} = fenrir_wait:await(H,15000),
            Store ! {release,Ref},
            wait_replacement(fenrir_wait,element(1,H),300)
    end,
    %% A barrier through the worker means the original request has left it.
    case Name of worker_kill -> ok; _ -> _ = sys:get_state(w1,30000) end,
    whereis(fenrir_wait) ! {'DOWN',Job,process,self(),{completed,{spurious,#{}}}},
    0 = fenrir_wait:count(),
    timeout = fenrir_wait:await(H,0),
    Counts.

wait_replacement(_,_,0) -> error(restart_timeout);
wait_replacement(Name,Old,N) ->
    case whereis(Name) of
        P when is_pid(P), P =/= Old -> ok;
        _ -> timer:sleep(10), wait_replacement(Name,Old,N-1)
    end.

scenario(Name,Tokens,Cfg=#{db:=Db}) ->
    false = filelib:is_file(Db),
    T = maps:get(0,Tokens),
    Mutant = case Name of no_dedup -> no_dedup; respond_before_commit -> respond_before_commit; _ -> normal end,
    Setup = Cfg#{mutant=>Mutant},
    Sup = start(Setup),
    try
        case Name of
            respond_before_commit ->
                Gate = arm(s3_before_commit),
                Expected = receipt(0),
                Expected = answer(submit(T,0)),
                Store = held(Gate),
                [0,0,0] = read_counts(Db),
                Store ! {release,Gate},
                #{name=>Name,detected=>reply_without_records};
            _ ->
                Counts = first(Name,T,Db),
                0 = fenrir_wait:count(),
                Snapshot = fenrir_store:snapshot(),
                ExpectedStore = case Name of before_dispatch -> empty(); _ -> full(0) end,
                ExpectedState = [ExpectedStore,empty()],
                ExpectedState = Snapshot,
                stop(Sup),
                Sup2 = start(Setup),
                try
                    Snapshot = fenrir_store:snapshot(),
                    {Tenant,Digest} = case Name of foreign->{1,0}; changed->{0,1}; _->{0,0} end,
                    Retry = submit(maps:get(Tenant,Tokens),Digest),
                    Reply = answer(Retry),
                    {#{},#{}} = sys:get_state(fenrir_wait),
                    Final = fenrir_store:snapshot(),
                    case Name of
                        no_dedup ->
                            {accepted,[0,0,0,1,1]} = Reply,
                            [2,2,1] = read_counts(Db),
                            #{name=>Name,detected=>duplicate_job};
                        _ ->
                            Want = case Name of changed -> {conflict,0,0}; _ -> receipt(Tenant) end,
                            Want = Reply,
                            Other = case Name of foreign -> full(1); _ -> empty() end,
                            ExpectedFinal = [full(0),Other],
                            ExpectedFinal = Final,
                            receive {fenrir_wait,_,_} -> error(duplicate_response) after 0 -> ok end,
                            #{name=>Name,at_boundary=>Counts,recovered=>Snapshot,final=>Final,
                              retry=>tuple_to_list(Reply),response=>element(1,Reply),waiters=>fenrir_wait:count()}
                    end
                after stop(Sup2) end
        end
    after
        case is_process_alive(Sup) of true -> stop(Sup); false -> ok end
    end.
