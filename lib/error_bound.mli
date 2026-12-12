(** Diagnostics for leaf-mean gaps in an EV graph.

    Unweighted leaf-mean EV is not Lipschitz for either the default [`Ev]
    phantom or the repaired [`Mass] distance: distance 0 can hide a nonzero
    EV gap when a zero-mass child is unmatched. The [d/2] leaf-mean bound
    holds only for same-shape, phantom-free alignments. These helpers report
    the gap; they do not certify exploitability. *)

(** Compute the maximum leaf-level EV error for a single merge.
    Given two trees and their merged representative, returns
    the maximum absolute difference between any leaf in the originals
    and the corresponding leaf in the merged tree. *)
val max_leaf_error
  :  ?distance_config:Distance.config
  -> 'a Tree.t
  -> 'a Tree.t
  -> 'a Tree.t  (* merged *)
  -> float

(** Compute the EV error bound for an entire EV graph.
    Returns (max_error, avg_error, errors_by_cluster). *)
val graph_error_analysis
  :  'a Ev_graph.t
  -> float * float * (int * float) list

(** Compare each cluster's leaf-mean gap to its distance to the representative.
    [passed] means the gap is at most that distance. This is a diagnostic, not
    the repaired Bellman bound, and it can fail when unmatched children move
    the leaf mean. Returns (cluster_index, ev_error, distance_bound, passed). *)
val verify_bounds
  :  ?distance_config:Distance.config
  -> 'a Ev_graph.t
  -> (int * float * float * bool) list

(** Report on bound verification. *)
val report
  :  ?distance_config:Distance.config
  -> 'a Ev_graph.t
  -> string
