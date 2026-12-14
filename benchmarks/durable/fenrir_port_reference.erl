%% Benchmark launch configuration for the persistent A3 packet adapter.
-module(fenrir_port_reference).
-export([start_link/1]).

start_link(Name) ->
    fenrir_native_worker:start_link(Name, #{launcher => os:getenv("FENRIR_REFERENCE_PORT")}).
