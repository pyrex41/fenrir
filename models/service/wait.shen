\\ fenrir-wait/1. A volatile attempt has a linear response route and,
\\ after dispatch, an independently progressing transaction. The attempt
\\ index in a finite list stands for a fresh owner/monitor reference.
\\ Load accepted-job.shen first. Deliberate mutants affect one rule each.
(define sw.initial
  Tenants Requests ->
    [(map (/. R [cold none]) Requests) (svc.empty-stores Tenants)])

(define sw.advance
  _ register [cold none] -> [registered none]
  _ dispatch [registered none] -> [running none]
  leak cancel [registered none] -> [leaked none]
  _ cancel [registered none] -> [closed none]
  _ cancel [running none] -> [detached none]
  _ cancel [ready R] -> [stale R]
  early reply [running none] -> [answered premature]
  _ reply [ready R] -> [answered R]
  _ reply [stale R] -> [discarded R]
  _ duplicate [answered R] -> [sealed R]
  _ kill [running none] -> [lost none]
  _ kill [detached none] -> [closed none]
  _ kill [ready _] -> [lost none]
  _ kill [stale _] -> [closed none]
  _ _ _ -> disabled)

(define sw.restart
  [registered none] -> [closed none]
  [answered R] -> [sealed R]
  A -> (let B (sw.advance correct kill A) (if (= B disabled) A B)))

(define sw.commit
  Mode [T K D] [Phase none] Stores ->
    (let Store (svc.store T Stores)
         Apply (if (and (= Mode repeat) (element? [K D [receipt T K D 0 0]] (svc.keys Store)))
                   (svc.submit-with none T K D Store)
                   (svc.submit T K D Store))
         Attempt [(if (= Phase running) ready stale) (nth 2 Apply)]
      [Attempt (svc.replace T (hd Apply) Stores)])
    where (element? Phase [running detached])
  _ _ _ _ -> disabled)

(define sw.install
  disabled _ _ -> disabled
  [A Stores] I Attempts -> [(svc.replace I A Attempts) Stores])

(define sw.step
  _ _ restart [Attempts Stores] ->
    (let New (map (function sw.restart) Attempts)
      (if (= New Attempts) disabled [New Stores]))
  Mode Requests [I commit] [Attempts Stores] ->
    (sw.install (sw.commit Mode (nth (+ I 1) Requests) (nth (+ I 1) Attempts) Stores) I Attempts)
  Mode _ [I Action] [Attempts Stores] ->
    (let Next (sw.advance Mode Action (nth (+ I 1) Attempts))
      (if (= Next disabled) disabled [(svc.replace I Next Attempts) Stores])))
