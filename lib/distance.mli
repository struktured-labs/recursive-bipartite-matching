(** Recursive bipartite matching distance on trees.

    Computes the distance between two rooted trees by recursively applying
    minimum-cost bipartite matching (Hungarian method) on children at each
    level. Leaves ground the recursion with a leaf distance.

    Structural mismatches (one tree has children the other doesn't) incur a
    phantom penalty. [`Ev] (the historical default) is symmetric and
    nonnegative but is not a pseudometric. [`Mass] is the repaired distance
    [rbmR_config]: the phantom cost is absolute leaf mass, equal to the
    distance to the empty node. *)

(** Configuration for the distance computation *)
type config = {
  phantom_penalty : [ `Ev | `Size of float | `Constant of float | `Mass ];
  (** How to penalize matching a subtree against a phantom (structural mismatch):
      - [`Ev]: penalty = |EV(subtree)|. Not 1-Lipschitz; the triangle inequality fails.
      - [`Size scale]: penalty = scale * size(subtree)
      - [`Constant c]: penalty = c for any unmatched subtree
      - [`Mass]: penalty = absolute leaf mass. With absolute leaf distance this
        is the repaired pseudometric. *)
  leaf_distance : (float -> float -> float);
  (** Distance between two leaf values. Default: absolute difference. *)
}

val default_config : config

(** Repaired configuration: [`Mass] phantoms and absolute leaf distance.
    A leaf [v] against a node costs [|v| + mass(node)]. *)
val rbmR_config : config

(** [compute t1 t2] returns the recursive bipartite matching distance
    between trees [t1] and [t2] using default configuration. *)
val compute : 'a Tree.t -> 'a Tree.t -> float

(** [compute_with_config ~config t1 t2] with explicit configuration. *)
val compute_with_config : config:config -> 'a Tree.t -> 'a Tree.t -> float

(** [compute_with_matching ~config t1 t2] returns both the distance and
    the optimal matching at the root level (for use in merging). *)
val compute_with_matching
  :  config:config
  -> 'a Tree.t
  -> 'a Tree.t
  -> float * (int * int) list

(** Coarse structural fingerprint. Quantizes leaf values and is not injective.
    Not used as a cache key. *)
val structural_hash : 'a Tree.t -> int

(** Memoized distance under [default_config]. The cache key is the exact
    float bits, the unordered tree shape, and the distance configuration.
    Hash collisions do not alias distinct keys. *)
val compute_memoized : 'a Tree.t -> 'a Tree.t -> float

(** [compute_memoized_with_config ~config t1 t2]. Distinct phantom penalties
    and distinct leaf-distance closures do not share cache entries. *)
val compute_memoized_with_config
  :  config:config
  -> 'a Tree.t
  -> 'a Tree.t
  -> float

(** Cache management for memoized distance. *)
module Memo : sig
  type memo_stats = {
    hits : int;
    misses : int;
  } [@@deriving sexp]

  (** Clear the memoization cache and reset hit/miss counters. *)
  val clear : unit -> unit

  (** Return current cache hit/miss statistics. *)
  val stats : unit -> memo_stats
end

(** [compute_truncated ~max_depth t1 t2] stops recursing at [max_depth].

    With [rbmR_config] (or any [`Mass] phantom) the cutoff is the absolute
    difference of leaf sums, which is a lower bound on the full repaired
    distance. With every other phantom the cutoff is [|EV(t1) - EV(t2)|],
    which is not a lower bound. *)
val compute_truncated
  :  ?config:config
  -> max_depth:int
  -> 'a Tree.t
  -> 'a Tree.t
  -> float

(** [compute_progressive ~threshold t1 t2] deepens a sound truncation.

    For [`Mass] phantoms, depth 2 and then depth 4 are leaf-sum lower bounds.
    If a lower bound already exceeds [threshold], the function returns that
    bound and the depth that produced it ([2] or [4]). The returned number is
    then a lower bound, not always the exact distance. Otherwise it returns
    the exact distance and [Int.max_value].

    For every other phantom the truncation is not a lower bound, so the
    function returns the exact distance and [Int.max_value]. *)
val compute_progressive
  :  ?config:config
  -> threshold:float
  -> 'a Tree.t
  -> 'a Tree.t
  -> float * int
