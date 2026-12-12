%% fenrir-wait/1. This server owns response routes, never transactions.
%% Each submitter runs independently of the owner and finishes even if the
%% result route is removed. The two monitors are private to this server.
-module(fenrir_wait).
-behaviour(gen_server).
-export([start_link/0, open/0, dispatch/5, cancel/1, await/2, count/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2]).

start_link() -> gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% Bind all later operations to the same incarnation. If it dies, the
%% owner observes indeterminate, never a rollback or automatic redispatch.
open() ->
    Server = whereis(?MODULE),
    Ref = make_ref(),
    Watch = monitor(process, Server),
    try gen_server:call(Server, {open,Ref}) of
        ok -> {Server,Ref,Watch}
    catch exit:Why ->
        gen_server:cast(Server, {abandon,self(),Ref}),
        demonitor(Watch,[flush]),
        exit(Why)
    end.

dispatch({Server,Ref,_}, Credential, Key, Digest, Payload) ->
    %% Authenticate in fenrir_front as with synchronous submit. Keep the
    %% credential out of the route table and gen_server request messages.
    Ticket = make_ref(),
    Submitter = spawn(fun() ->
        Watch = monitor(process,Server),
        receive
            {Ticket,go} ->
                demonitor(Watch,[flush]),
                Outcome = try fenrir_front:submit(Credential,Key,Digest,Payload)
                          catch _:_ -> {indeterminate,#{}} end,
                exit({completed,Outcome});
            {Ticket,stop} -> ok;
            {'DOWN',Watch,process,Server,_} -> ok
        after 10000 -> exit(dispatch_expired)
        end
    end),
    try gen_server:call(Server,{dispatch,Ref,Submitter,Ticket})
    catch exit:_ -> indeterminate end.

cancel({Server,Ref,Watch}) ->
    try gen_server:call(Server,{cancel,Ref}) of
        cancelled -> demonitor(Watch,[flush]), cancelled;
        Result -> Result
    catch exit:_ -> indeterminate end.

%% Timeout leaves the wait active. The caller can poll again or cancel.
%% If cancel returns settled, a response already in the mailbox remains readable.
await({Server,Ref,Watch}, Timeout) ->
    receive
        {?MODULE,Ref,Result} -> demonitor(Watch,[flush]), Result;
        {'DOWN',Watch,process,Server,_} -> {indeterminate,#{}}
    after Timeout -> timeout
    end.

count() -> gen_server:call(?MODULE,count).

init([]) -> {ok,{#{},#{}}}.

handle_call({open,Ref},{Owner,_},{Routes,Monitors}) when not is_map_key(Ref,Routes) ->
    M = monitor(process,Owner),
    {reply,ok,{Routes#{Ref=>{Owner,M,none}},Monitors#{M=>{owner,Ref}}}};
handle_call({dispatch,Ref,Pid,Ticket},{Owner,_},{Routes,Monitors}=State) ->
    case maps:get(Ref,Routes,none) of
        {Owner,M,none} ->
            Job = monitor(process,Pid),
            Pid ! {Ticket,go},
            {reply,ok,{Routes#{Ref=>{Owner,M,Job}},Monitors#{Job=>{submit,Ref}}}};
        _ ->
            Pid ! {Ticket,stop},
            {reply,refused,State}
    end;
handle_call({cancel,Ref},{Owner,_},{Routes,_}=State) ->
    case maps:get(Ref,Routes,none) of
        {Owner,_,_} -> {reply,cancelled,remove(Ref,State)};
        none -> {reply,settled,State};
        _ -> {reply,refused,State}
    end;
handle_call(count,_,{Routes,_}=State) -> {reply,map_size(Routes),State};
handle_call(_,_,State) -> {reply,refused,State}.

handle_cast({abandon,Owner,Ref},{Routes,_}=State) ->
    case maps:get(Ref,Routes,none) of
        {Owner,_,_} -> {noreply,remove(Ref,State)};
        _ -> {noreply,State}
    end;
handle_cast(_,State) -> {noreply,State}.

handle_info({'DOWN',M,process,_,Reason},{Routes,Monitors}=State) ->
    case maps:get(M,Monitors,none) of
        {owner,Ref} -> {noreply,remove(Ref,State)};
        {submit,Ref} ->
            {Owner,_,M} = maps:get(Ref,Routes),
            Result = case Reason of
                         {completed,Reply} -> Reply;
                         _ -> {indeterminate,#{}}
                     end,
            Owner ! {?MODULE,Ref,Result},
            {noreply,remove(Ref,State)};
        none -> {noreply,State}
    end;
handle_info(_,State) -> {noreply,State}.

remove(Ref,{Routes,Monitors}) ->
    {{_,Owner,Job},Rest} = maps:take(Ref,Routes),
    demonitor(Owner,[flush]),
    case Job of none -> ok; _ -> demonitor(Job,[flush]) end,
    {Rest,maps:without([Owner,Job],Monitors)}.
