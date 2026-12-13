Definition bit0 (x0 x1 x2 x3 : bool) : bool :=
  (orb (andb x2 true) (orb (andb (negb x1) (andb x3 true)) (orb (andb x1 (andb (negb x3) true)) (orb (andb x0 true) false)))).
Definition bit1 (x0 x1 x2 x3 : bool) : bool :=
  (orb (andb x2 (andb x3 true)) (orb (andb x1 (andb x3 true)) (orb (andb x0 (andb x1 true)) false))).
