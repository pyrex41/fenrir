#!/usr/bin/env escript
%% Use the image and binaries produced by check-supervised-recovery.sh fenrir-fast-spt.
-mode(compile).
main([Out]) ->
    true = os:putenv("FENRIR_SQLITE_PORT", filename:join(Out, "sqlite-port")),
    true = code:add_patha(filename:join(Out, "ebin")),
    ok = application:load(fenrir_service),
    {ok, Modules} = application:get_key(fenrir_service, modules),
    {ok, Names} = application:get_key(fenrir_service, registered),
    true = lists:member(fenrir_batch, Names),
    [begin true = lists:member(M, Modules), {module,M} = code:ensure_loaded(M) end
     || M <- [fenrir_batch, fenrir_native_worker]],
    fenrir_faults:init(),
    Image = filename:join(Out, "guest/image.json"),
    Tender = filename:join(os:getenv("FENRIR_SOLO5"), "bin/solo5-spt"),
    Guest = filename:join(Out, "native.spt"),
    {Tokens, Bindings} = fenrir_authority:campaign_credentials(2),
    {ok, Dir} = file:get_cwd(),
    Config = #{image => Image, tenants => 2, submit_credentials => Bindings,
               console_dir => Dir, launcher => "/src/host/service/priv/spt-launch"},
    Native = #{image => Guest, tender => Tender, image_sha256 => digest(Guest),
               tender_sha256 => digest(Tender)},
    {error, invalid_native_config} = fenrir_service_sup:start_link(
        Config#{native => Native#{image_sha256 := <<0:256>>}}),
    [load(Config#{native => Native#{batch => B}, workers => 10,
                   db => filename:join(Dir, atom_to_list(B) ++ ".db")}, maps:get(0, Tokens), B)
     || B <- [false,true]],
    reuse(Image, Dir, Config).

digest(File) ->
    {ok, Bytes} = file:read_file(File),
    crypto:hash(sha256, Bytes).

load(Config, Token, Batch) ->
    false = filelib:is_file(maps:get(db, Config)),
    ok = application:set_env(fenrir_service, config, Config),
    {ok, _} = application:ensure_all_started(fenrir_service),
    try
        Batch = is_pid(whereis(fenrir_batch)),
        Parent = self(),
        {_, Before} = fenrir_store:io_counters(),
        {Us, _} = timer:tc(fun() ->
            [spawn_link(fun() ->
                [begin
                     K = 4294967296 + Lane * 50 + I,
                     {{accepted, [0,K,1,N,N]}, _} = fenrir_front:submit(Token,K,1,<<1>>)
                 end || I <- lists:seq(1,50)],
                Parent ! done
            end) || Lane <- lists:seq(1,10)],
            [receive done -> ok after 60000 -> error(timeout) end || _ <- lists:seq(1,10)]
        end),
        {_, After} = fenrir_store:io_counters(),
        500 = length(fenrir_store:pending_jobs()),
        io:format("batch=~p 500 fresh requests: ~p us, ~p syncs~n", [Batch, Us, After-Before]),
        [wide_digest(Token,K,D) || {K,D} <- [{0,256},{1,-256},{4294967296,9223372036854775552}]],
        {{accepted, [0,4294967347,1,_,_]}, _} = fenrir_front:submit(Token,4294967347,1,<<1>>),
        503 = length(fenrir_store:pending_jobs())
    after application:stop(fenrir_service) end.

%% Seed through the store's wider contract, then retry with the low byte.
wide_digest(Token,K,D) ->
    Writes = [{data,<<"Write">>,<<"StageJob">>,[]},
              {data,<<"Write">>,<<"PutReport">>,[{int,D},{bytes,<<0>>}]},
              {data,<<"Write">>,<<"RecordKey">>,[{int,K},{int,D}]}],
    Chain = lists:foldr(fun(W,A) -> {data,<<"Writes">>,<<"Then">>,[W,A]} end,
                        {data,<<"Writes">>,<<"Done">>,[]}, Writes),
    Tx = {data,<<"Tx">>,<<"Tx">>,[{data,<<"Cap">>,<<"Tenant">>,[{int,0}]},
                                  {data,<<"Guard">>,<<"Once">>,[{int,K}]},Chain]},
    {reply,{data,<<"Reply">>,<<"Committed">>,[_]}} = fenrir_store:commit({tenant,0},Tx),
    {{conflict,0,K},_} = fenrir_front:submit(Token,K,0,<<0>>).

reuse(Image, Dir, Config) ->
    {ok, Pin} = fenrir_a4_image:admit(Image, handler_v1),
    {ok, Store} = fenrir_store:start_link(#{db => filename:join(Dir, "reuse.db"),
                                           tenants => 2, maintenance_operator => self()}),
    {ok, Worker} = fenrir_worker:start_link(reuse_worker,
        Config#{a4_v1_pin => Pin, a4_launch_dir => Dir, reuse_launch => true}),
    unlink(Worker),
    #{launch_owner := Owner, image_info := #{<<"image">> := Copy}} = sys:get_state(Worker),
    Ref = monitor(process, Owner),
    try
        Run = fun() -> fenrir_worker:run(Worker, {tenant,0}, {submit,1,1,<<1>>}) end,
        {ok, Value, _} = Run(),
        {ok, Value, _} = Run(),
        #{launch_owner := Owner, image_info := #{<<"image">> := Copy}} = sys:get_state(Worker),
        true = filelib:is_file(Copy)
    after
        exit(Worker, kill),
        gen_server:stop(Store)
    end,
    receive {'DOWN', Ref, process, Owner, normal} -> ok after 5000 -> error(cleanup) end,
    false = filelib:is_file(Copy),
    io:format("A4 reuse and kill cleanup passed~n").
