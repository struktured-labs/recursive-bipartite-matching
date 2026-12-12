import RBM.Matching

/-!
# Carmelo's recursive bipartite matching (RBM) distance — faithful model

Mirrors `lib/tree.ml` and `lib/distance.ml` of
`recursive-bipartite-matching` (blackmage: /mnt/data/projects/recursive-bipartite-matching).
Labels are irrelevant to the distance and are dropped; floats are modelled as reals and
`Hungarian.solve_rectangular` by its specification `paddedMin`.
-/

noncomputable section

namespace RBM

/-- `'a Tree.t` without labels: `Leaf {value}` or `Node {children}` (children unordered). -/
inductive Tree where
  | leaf (v : ℝ)
  | node (cs : List Tree)

namespace Tree

mutual
/-- Sum of leaf values (`fold_leaves`). -/
def leafSum : Tree → ℝ
  | .leaf v => v
  | .node cs => leafSumL cs
def leafSumL : List Tree → ℝ
  | [] => 0
  | c :: cs => leafSum c + leafSumL cs
end

mutual
/-- Number of leaves. -/
def leafCount : Tree → ℕ
  | .leaf _ => 1
  | .node cs => leafCountL cs
def leafCountL : List Tree → ℕ
  | [] => 0
  | c :: cs => leafCount c + leafCountL cs
end

mutual
/-- `Tree.size`: number of nodes. -/
def size : Tree → ℕ
  | .leaf _ => 1
  | .node cs => 1 + sizeL cs
def sizeL : List Tree → ℕ
  | [] => 0
  | c :: cs => size c + sizeL cs
end

/-- `Tree.ev`: mean of the leaf values, `0` if there are none. -/
def ev (t : Tree) : ℝ := if t.leafCount = 0 then 0 else t.leafSum / t.leafCount

end Tree

/-- `phantom_penalty : [ `Ev | `Size of float | `Constant of float ]`. -/
inductive Phantom where
  | ev
  | size (scale : ℝ)
  | const (c : ℝ)

/-- `Distance.config`. -/
structure Config where
  phantom : Phantom
  leafDist : ℝ → ℝ → ℝ

/-- `Distance.default_config`: `Ev` phantoms, `|a - b|` on leaves. -/
def Config.default : Config := ⟨.ev, fun a b => |a - b|⟩

/-- `phantom_cost`. -/
def phantomCost (C : Config) (t : Tree) : ℝ :=
  match C.phantom with
  | .ev => |t.ev|
  | .size s => s * t.size
  | .const c => c

lemma sizeOf_get_lt (cs : List Tree) (i : Fin cs.length) :
    sizeOf (cs.get i) < sizeOf (Tree.node cs) := by
  have := List.sizeOf_lt_of_mem (List.get_mem cs i)
  simp only [Tree.node.sizeOf_spec]
  omega

/-- **The RBM distance** (`Distance.compute_with_config` / `compute_impl`).
* leaf–leaf: `leaf_distance v w`;
* leaf–node (either order): `|ev leaf - ev node| + phantom_cost node`;
* node–node: optimal padded matching of the children, where the cost of a real pair is the
  recursive distance and a child left against a phantom costs its `phantom_cost`.
  (The OCaml special cases with 0 children coincide with this formula.) -/
def rbm (C : Config) : Tree → Tree → ℝ
  | .leaf v, .leaf w => C.leafDist v w
  | .leaf v, .node cs => |v - (Tree.node cs).ev| + phantomCost C (.node cs)
  | .node cs, .leaf v => |v - (Tree.node cs).ev| + phantomCost C (.node cs)
  | .node cs, .node ds =>
      paddedMin (fun (i : Fin cs.length) (j : Fin ds.length) => rbm C (cs.get i) (ds.get j))
        (fun i => phantomCost C (cs.get i)) (fun j => phantomCost C (ds.get j))
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds j
  omega

/-- `compute_truncated`: below `max_depth` compare subtrees by `|EV₁ - EV₂|` only.
`rbmTrunc C k` is `compute_truncated_impl` with `max_depth - depth = k`. -/
def rbmTrunc (C : Config) : ℕ → Tree → Tree → ℝ
  | 0, t1, t2 => |t1.ev - t2.ev|
  | _ + 1, .leaf v, .leaf w => C.leafDist v w
  | _ + 1, .leaf v, .node cs => |v - (Tree.node cs).ev| + phantomCost C (.node cs)
  | _ + 1, .node cs, .leaf v => |v - (Tree.node cs).ev| + phantomCost C (.node cs)
  | k + 1, .node cs, .node ds =>
      paddedMin (fun (i : Fin cs.length) (j : Fin ds.length) => rbmTrunc C k (cs.get i) (ds.get j))
        (fun i => phantomCost C (cs.get i)) (fun j => phantomCost C (ds.get j))

/-! ## Unconditional pseudometric-style properties -/

/-- **Nonnegativity.** -/
theorem rbm_nonneg (C : Config) (hL : ∀ v w, 0 ≤ C.leafDist v w) (hP : ∀ t, 0 ≤ phantomCost C t) :
    ∀ t1 t2, 0 ≤ rbm C t1 t2
  | .leaf v, .leaf w => by rw [rbm]; exact hL v w
  | .leaf v, .node cs => by rw [rbm]; exact add_nonneg (abs_nonneg _) (hP _)
  | .node cs, .leaf v => by rw [rbm]; exact add_nonneg (abs_nonneg _) (hP _)
  | .node cs, .node ds => by
      rw [rbm]
      exact paddedMin_nonneg _ _ _ (fun i j => rbm_nonneg C hL hP (cs.get i) (ds.get j))
        (fun _ => hP _) (fun _ => hP _)
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds j
  omega

/-- **Reflexivity** `d(T, T) = 0`. -/
theorem rbm_self (C : Config) (hL0 : ∀ v, C.leafDist v v = 0) (hL : ∀ v w, 0 ≤ C.leafDist v w)
    (hP : ∀ t, 0 ≤ phantomCost C t) : ∀ t, rbm C t t = 0
  | .leaf v => by rw [rbm]; exact hL0 v
  | .node cs => by
      rw [rbm]
      exact paddedMin_diag_zero _ _ _ (fun i => rbm_self C hL0 hL hP (cs.get i))
        (fun i j => rbm_nonneg C hL hP _ _) (fun _ => hP _) (fun _ => hP _)
termination_by t => sizeOf t
decreasing_by
  have := sizeOf_get_lt cs i
  omega

/-- **Symmetry** `d(T₁, T₂) = d(T₂, T₁)` (whenever the leaf distance is symmetric). -/
theorem rbm_symm (C : Config) (hLs : ∀ v w, C.leafDist v w = C.leafDist w v) :
    ∀ t1 t2, rbm C t1 t2 = rbm C t2 t1
  | .leaf v, .leaf w => by rw [rbm, rbm]; exact hLs v w
  | .leaf v, .node cs => by rw [rbm, rbm]
  | .node cs, .leaf v => by rw [rbm, rbm]
  | .node cs, .node ds => by
      rw [rbm, rbm]
      have hW : (fun (j : Fin ds.length) (i : Fin cs.length) => rbm C (ds.get j) (cs.get i))
          = fun j i => rbm C (cs.get i) (ds.get j) := by
        funext j i; exact rbm_symm C hLs (ds.get j) (cs.get i)
      rw [hW]
      exact (paddedMin_transpose _ _ _).symm
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  all_goals
    have := sizeOf_get_lt cs i
    have := sizeOf_get_lt ds j
    omega

/-! ## Triangle inequality (conditional — the corrected version of WRITEUP `10.1) -/

/-- **Triangle inequality.** With absolute-difference leaves, nonnegative phantoms, and the
three conditions below, the RBM distance satisfies the triangle inequality, hence is a
pseudometric. `hLip` (phantom cost is 1-Lipschitz) and `hPT` (phantom triangle property)
are the hypotheses of WRITEUP `10.1; `hEV` is the extra condition the leaf–node branch of
`compute_impl` needs, which the writeup's proof does not cover. -/
theorem rbm_triangle (C : Config) (hAbs : ∀ v w, C.leafDist v w = |v - w|)
    (hP : ∀ t, 0 ≤ phantomCost C t)
    (hLip : ∀ s s', phantomCost C s ≤ rbm C s s' + phantomCost C s')
    (hPT : ∀ s s', rbm C s s' ≤ phantomCost C s + phantomCost C s')
    (hEV : ∀ cs ds, |(Tree.node cs).ev - (Tree.node ds).ev| + phantomCost C (.node ds)
        ≤ phantomCost C (.node cs) + rbm C (.node cs) (.node ds)) :
    ∀ t1 t2 t3, rbm C t1 t3 ≤ rbm C t1 t2 + rbm C t2 t3
  | .leaf v, .leaf w, .leaf u => by
      simp only [rbm, hAbs]; exact abs_sub_le v w u
  | .leaf v, .leaf w, .node es => by
      simp only [rbm, hAbs]; linarith [abs_sub_le v w (Tree.node es).ev]
  | .leaf v, .node ds, .leaf u => by
      simp only [rbm, hAbs]
      have := abs_sub_le v (Tree.node ds).ev u
      have := abs_sub_comm u (Tree.node ds).ev
      linarith [hP (Tree.node ds)]
  | .leaf v, .node ds, .node es => by
      rw [rbm, rbm]
      have := hEV ds es
      linarith [abs_sub_le v (Tree.node ds).ev (Tree.node es).ev]
  | .node cs, .leaf w, .leaf u => by
      simp only [rbm, hAbs]
      have := abs_sub_le u w (Tree.node cs).ev
      have := abs_sub_comm u w
      linarith
  | .node cs, .leaf w, .node es => by
      have e1 : rbm C (.node cs) (.leaf w) = |w - (Tree.node cs).ev| + phantomCost C (.node cs) := by
        rw [rbm]
      have e2 : rbm C (.leaf w) (.node es) = |w - (Tree.node es).ev| + phantomCost C (.node es) := by
        rw [rbm]
      rw [e1, e2]
      have := hPT (.node cs) (.node es)
      linarith [abs_nonneg (w - (Tree.node cs).ev), abs_nonneg (w - (Tree.node es).ev)]
  | .node cs, .node ds, .leaf u => by
      have e1 : rbm C (.node cs) (.leaf u) = |u - (Tree.node cs).ev| + phantomCost C (.node cs) := by
        rw [rbm]
      have e2 : rbm C (.node ds) (.leaf u) = |u - (Tree.node ds).ev| + phantomCost C (.node ds) := by
        rw [rbm]
      rw [e1, e2]
      have h1 := hEV ds cs
      have h2 := rbm_symm C (fun v w => by rw [hAbs, hAbs, abs_sub_comm]) (.node ds) (.node cs)
      linarith [abs_sub_le u (Tree.node ds).ev (Tree.node cs).ev,
        abs_sub_comm (Tree.node ds).ev (Tree.node cs).ev]
  | .node cs, .node ds, .node es => by
      rw [rbm, rbm, rbm]
      have hs := rbm_symm C (fun v w => by rw [hAbs, hAbs, abs_sub_comm])
      exact paddedMin_triangle _ _ _ _ _ _
        (fun i j l => rbm_triangle C hAbs hP hLip hPT hEV (cs.get i) (ds.get j) (es.get l))
        (fun i j => hLip _ _)
        (fun j l => by rw [hs]; exact hLip _ _ |>.trans (by linarith))
        (fun i l => hPT _ _)
        (fun _ => hP _)
termination_by t1 t2 t3 => sizeOf t1 + sizeOf t2 + sizeOf t3
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds j
  have := sizeOf_get_lt es l
  omega

end RBM
