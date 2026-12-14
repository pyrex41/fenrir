%% Coalesce only already queued requests. One turn drains at most ten
%% consecutive calls for a single scope, in arrival order.
-module(fenrir_batch).
-behaviour(gen_server).
-export([start_link/0, commit/2, init/1, handle_call/3, handle_cast/2, handle_info/2]).

start_link() -> gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).
commit(Scope, Tx) ->
    try gen_server:call(?MODULE, {Scope, Tx}, 65000)
    catch exit:_ -> {indeterminate, batch_unavailable}
    end.

init([]) -> {ok, []}.
handle_call({Scope, Tx}, From, Pending) ->
    Group = case Pending of
        [{Scope, _, _}|_] when length(Pending) < 10 -> Pending;
        [] -> self() ! flush, [];
        _ -> flush(Pending), []
    end,
    {noreply, [{Scope, From, Tx}|Group]}.
handle_cast(_, S) -> {noreply, S}.
handle_info(flush, Pending) -> flush(Pending), {noreply, []};
handle_info(_, S) -> {noreply, S}.

flush([{Scope, From, Tx}]) ->
    gen_server:reply(From, fenrir_store:commit(Scope, Tx));
flush([{Scope, _, _}|_] = Pending) ->
    Calls = lists:reverse(Pending),
    case fenrir_store:commit_batch(Scope, [Tx || {_, _, Tx} <- Calls]) of
        {reply, Results} ->
            lists:zipwith(fun({_, From, _}, R) -> gen_server:reply(From, {reply, R}) end,
                          Calls, Results);
        Error -> [gen_server:reply(From, Error) || {_, From, _} <- Calls]
    end.
