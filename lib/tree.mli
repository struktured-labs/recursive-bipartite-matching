(** Labeled rooted trees with payoff-valued leaves.

    The fundamental data structure for recursive bipartite matching distance.
    Children are unordered — the distance function finds the optimal alignment. *)

type 'a t =
  | Leaf of { value : float; label : 'a }
  | Node of { children : 'a t list; label : 'a }
[@@deriving sexp, compare]

val leaf : label:'a -> value:float -> 'a t
val node : label:'a -> children:'a t list -> 'a t

(** Number of nodes (internal + leaves) *)
val size : _ t -> int

(** Depth of deepest leaf *)
val depth : _ t -> int

(** Number of leaves *)
val num_leaves : _ t -> int

(** Map over labels *)
val map_label : 'a t -> f:('a -> 'b) -> 'b t

(** Transform all leaf values *)
val map_values : 'a t -> f:(float -> float) -> 'a t

(** Fold over all leaf values *)
val fold_leaves : _ t -> init:'b -> f:('b -> float -> 'b) -> 'b

(** Expected value: average of all leaf values. Empty nodes have EV [0]. *)
val ev : _ t -> float

(** Sum of leaf values. Empty nodes sum to [0]. *)
val leaf_sum : _ t -> float

(** Absolute leaf mass: [|v|] at a leaf and the sum of child masses at a node.
    Equals the repaired distance from the tree to the empty node. *)
val mass : _ t -> float
