type 'a t = 'a Tree.t

type leaf_distance_fn = float -> float -> float

let sexp_of_leaf_distance_fn _ = Sexp.Atom "<fn>"
let leaf_distance_fn_of_sexp _ = fun a b -> Float.abs (a -. b)

type config = {
  phantom_penalty : [ `Ev | `Size of float | `Constant of float | `Mass ];
  leaf_distance : leaf_distance_fn;
} [@@deriving sexp]

let default_config =
  { phantom_penalty = `Ev
  ; leaf_distance = (fun a b -> Float.abs (a -. b))
  }

(** Repaired distance [rbmR]: phantom cost is absolute leaf mass, which is
    the distance to the empty node, and a leaf against a node costs
    [|v| + mass(node)] rather than [|v - EV| + |EV|]. *)
let rbmR_config =
  { phantom_penalty = `Mass
  ; leaf_distance = (fun a b -> Float.abs (a -. b))
  }

let phantom_cost config tree =
  match config.phantom_penalty with
  | `Ev -> Float.abs (Tree.ev tree)
  | `Size scale -> scale *. Float.of_int (Tree.size tree)
  | `Constant c -> c
  | `Mass -> Tree.mass tree

(** Leaf-versus-node cost. [`Mass] routes through the empty tree
    ([|v| + mass]); every other phantom keeps the historical
    [|EV(leaf) - EV(node)| + phantom(node)] formula. *)
let leaf_vs_node_cost config ~leaf_value node =
  match config.phantom_penalty with
  | `Mass -> Float.abs leaf_value +. Tree.mass node
  | `Ev | `Size _ | `Constant _ ->
    Float.abs (leaf_value -. Tree.ev node) +. phantom_cost config node

(** Value used when depth truncation stops. Only [`Mass] compares leaf sums,
    which is a lower bound of [rbmR]. [|EV|] is not a lower bound of the
    default distance. *)
let truncation_cutoff config t1 t2 =
  match config.phantom_penalty with
  | `Mass -> Float.abs (Tree.leaf_sum t1 -. Tree.leaf_sum t2)
  | `Ev | `Size _ | `Constant _ -> Float.abs (Tree.ev t1 -. Tree.ev t2)

let truncation_is_lower_bound config =
  match config.phantom_penalty with
  | `Mass -> true
  | `Ev | `Size _ | `Constant _ -> false

let rec compute_impl config (t1 : 'a t) (t2 : 'a t) : float * (int * int) list =
  match t1, t2 with
  | Leaf { value = v1; _ }, Leaf { value = v2; _ } ->
    (config.leaf_distance v1 v2, [])
  | Leaf { value = v; _ }, Node _ ->
    (* Leaf vs node. [`Mass] is [|v| + mass]; other phantoms keep
       [|EV(leaf) - EV(node)| + phantom(node)]. *)
    (leaf_vs_node_cost config ~leaf_value:v t2, [])
  | Node _, Leaf _ ->
    let d, m = compute_impl config t2 t1 in
    (d, List.map m ~f:(fun (a, b) -> (b, a)))
  | Node { children = c1; _ }, Node { children = c2; _ } ->
    let n1 = List.length c1 in
    let n2 = List.length c2 in
    match n1, n2 with
    | 0, 0 -> (0.0, [])
    | 0, _ ->
      let cost = List.sum (module Float) c2 ~f:(phantom_cost config) in
      (cost, [])
    | _, 0 ->
      let cost = List.sum (module Float) c1 ~f:(phantom_cost config) in
      (cost, [])
    | _, _ ->
      let a1 = Array.of_list c1 in
      let a2 = Array.of_list c2 in
      (* Build cost matrix: recursive distance between each pair *)
      let cost_matrix = Array.init n1 ~f:(fun i ->
        Array.init n2 ~f:(fun j ->
          let d, _ = compute_impl config a1.(i) a2.(j) in
          d))
      in
      let result = Hungarian.solve_rectangular cost_matrix
        ~phantom_cost_row:(fun i -> phantom_cost config a1.(i))
        ~phantom_cost_col:(fun j -> phantom_cost config a2.(j))
      in
      (result.cost, result.assignments)

let compute t1 t2 =
  let d, _ = compute_impl default_config t1 t2 in
  d

let compute_with_config ~config t1 t2 =
  let d, _ = compute_impl config t1 t2 in
  d

let compute_with_matching ~config t1 t2 =
  compute_impl config t1 t2

(** Coarse fingerprint. Quantized and not injective: do not use it as a cache key. *)
let rec structural_hash : type a. a Tree.t -> int = fun tree ->
  match tree with
  | Leaf { value; _ } ->
    let q = Float.iround_nearest_exn (value *. 100.0) in
    Hashtbl.hash (0, q)
  | Node { children; _ } ->
    let child_hashes = List.map children ~f:structural_hash in
    let sorted = List.sort child_hashes ~compare:Int.compare in
    let n = List.length sorted in
    Hashtbl.hash (1, n, sorted)

module Memo_key = struct
  type phantom =
    | Ev
    | Size of int64
    | Constant of int64
    | Mass
  [@@deriving compare, hash, sexp]

  type tree =
    | Leaf of int64
    | Node of tree list
  [@@deriving compare, hash, sexp]

  type t = {
    phantom : phantom;
    leaf_id : int;
    left : tree;
    right : tree;
  } [@@deriving compare, hash, sexp]

  let rec of_tree : type a. a Tree.t -> tree = function
    | Tree.Leaf { value; _ } -> Leaf (Int64.bits_of_float value)
    | Tree.Node { children; _ } ->
      Node (List.sort (List.map children ~f:of_tree) ~compare:compare_tree)
end

module Memo_table = Hashtbl.Make (Memo_key)

module Memo = struct
  type memo_stats = {
    hits : int;
    misses : int;
  } [@@deriving sexp]

  let cache = Memo_table.create ~size:1024 ()
  let memo_hits = ref 0
  let memo_misses = ref 0

  (* Physical identity of the leaf-distance closure. Two different closures
     never share a cache entry, even if they happen to agree on some inputs. *)
  let leaf_fns : (leaf_distance_fn * int) list ref = ref []
  let leaf_counter = ref 0

  let leaf_id f =
    match List.find !leaf_fns ~f:(fun (g, _) -> phys_equal f g) with
    | Some (_, i) -> i
    | None ->
      let i = !leaf_counter in
      leaf_counter := i + 1;
      leaf_fns := (f, i) :: !leaf_fns;
      i

  let clear () =
    Hashtbl.clear cache;
    memo_hits := 0;
    memo_misses := 0

  let stats () =
    { hits = !memo_hits; misses = !memo_misses }
end

let memo_key config t1 t2 =
  let phantom =
    match config.phantom_penalty with
    | `Ev -> Memo_key.Ev
    | `Size scale -> Memo_key.Size (Int64.bits_of_float scale)
    | `Constant c -> Memo_key.Constant (Int64.bits_of_float c)
    | `Mass -> Memo_key.Mass
  in
  { Memo_key.phantom
  ; leaf_id = Memo.leaf_id config.leaf_distance
  ; left = Memo_key.of_tree t1
  ; right = Memo_key.of_tree t2
  }

let rec compute_memoized_impl config (t1 : 'a Tree.t) (t2 : 'a Tree.t) : float =
  let key = memo_key config t1 t2 in
  match Hashtbl.find Memo.cache key with
  | Some d ->
    Memo.memo_hits := !(Memo.memo_hits) + 1;
    d
  | None ->
    Memo.memo_misses := !(Memo.memo_misses) + 1;
    let d =
      match t1, t2 with
      | Leaf { value = v1; _ }, Leaf { value = v2; _ } ->
        config.leaf_distance v1 v2
      | Leaf { value = v; _ }, Node _ ->
        leaf_vs_node_cost config ~leaf_value:v t2
      | Node _, Leaf _ ->
        compute_memoized_impl config t2 t1
      | Node { children = c1; _ }, Node { children = c2; _ } ->
        let n1 = List.length c1 in
        let n2 = List.length c2 in
        match n1, n2 with
        | 0, 0 -> 0.0
        | 0, _ ->
          List.sum (module Float) c2 ~f:(phantom_cost config)
        | _, 0 ->
          List.sum (module Float) c1 ~f:(phantom_cost config)
        | _, _ ->
          let a1 = Array.of_list c1 in
          let a2 = Array.of_list c2 in
          let cost_matrix = Array.init n1 ~f:(fun i ->
            Array.init n2 ~f:(fun j ->
              compute_memoized_impl config a1.(i) a2.(j)))
          in
          let result = Hungarian.solve_rectangular cost_matrix
            ~phantom_cost_row:(fun i -> phantom_cost config a1.(i))
            ~phantom_cost_col:(fun j -> phantom_cost config a2.(j))
          in
          result.cost
    in
    Hashtbl.set Memo.cache ~key ~data:d;
    d

let compute_memoized t1 t2 =
  compute_memoized_impl default_config t1 t2

let compute_memoized_with_config ~config t1 t2 =
  compute_memoized_impl config t1 t2

(** Depth-truncated RBM distance: recurse normally until [max_depth], then
    compare subtrees by |EV(T1) - EV(T2)| only.  This gives a LOWER BOUND
    on the full distance because the EV comparison is cheaper than the full
    recursive matching. *)
let rec compute_truncated_impl config ~max_depth ~depth
    (t1 : 'a Tree.t) (t2 : 'a Tree.t) : float =
  (* At or beyond max_depth: leaf-sum cutoff for [`Mass], EV cutoff otherwise. *)
  match depth >= max_depth with
  | true -> truncation_cutoff config t1 t2
  | false ->
    match t1, t2 with
    | Leaf { value = v1; _ }, Leaf { value = v2; _ } ->
      config.leaf_distance v1 v2
    | Leaf { value = v; _ }, Node _ ->
      leaf_vs_node_cost config ~leaf_value:v t2
    | Node _, Leaf _ ->
      compute_truncated_impl config ~max_depth ~depth t2 t1
    | Node { children = c1; _ }, Node { children = c2; _ } ->
      let n1 = List.length c1 in
      let n2 = List.length c2 in
      match n1, n2 with
      | 0, 0 -> 0.0
      | 0, _ ->
        List.sum (module Float) c2 ~f:(phantom_cost config)
      | _, 0 ->
        List.sum (module Float) c1 ~f:(phantom_cost config)
      | _, _ ->
        let a1 = Array.of_list c1 in
        let a2 = Array.of_list c2 in
        let cost_matrix = Array.init n1 ~f:(fun i ->
          Array.init n2 ~f:(fun j ->
            compute_truncated_impl config ~max_depth ~depth:(depth + 1)
              a1.(i) a2.(j)))
        in
        let result = Hungarian.solve_rectangular cost_matrix
          ~phantom_cost_row:(fun i -> phantom_cost config a1.(i))
          ~phantom_cost_col:(fun j -> phantom_cost config a2.(j))
        in
        result.cost

let compute_truncated ?(config = default_config) ~max_depth t1 t2 =
  compute_truncated_impl config ~max_depth ~depth:0 t1 t2

let compute_progressive ?(config = default_config) ~threshold t1 t2 =
  (* Early exit is sound only when the cutoff is a proved lower bound.
     For every other phantom, return the exact distance. *)
  match truncation_is_lower_bound config with
  | false ->
    let d_full = compute_with_config ~config t1 t2 in
    (d_full, Int.max_value)
  | true ->
    let d2 = compute_truncated_impl config ~max_depth:2 ~depth:0 t1 t2 in
    match Float.( > ) d2 threshold with
    | true -> (d2, 2)
    | false ->
      let d4 = compute_truncated_impl config ~max_depth:4 ~depth:0 t1 t2 in
      match Float.( > ) d4 threshold with
      | true -> (d4, 4)
      | false ->
        let d_full = compute_with_config ~config t1 t2 in
        (d_full, Int.max_value)
