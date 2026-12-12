import RBM.Repaired
import RBM.Counterexamples

/-!
# RBM vs EMD: where they coincide and where RBM sees more

* On one-stage (depth-1, chance-only) trees with `n` leaves each, RBM **is** `n·EMD`: the
  assignment form of the 1-D Wasserstein-1 distance between the uniform leaf distributions
  (Birkhoff–von Neumann: for equal-size uniform empirical measures the optimal transport
  plan can be taken to be a permutation). Both the default and the repaired RBM.
  EMD also controls the EV gap: `|EV₁ - EV₂| ≤ EMD`.
* At depth 2 with a decision after a chance event, two trees can have the **same terminal
  leaf multiset** (terminal EMD = 0, same EV) yet different game values (1 vs 0) — and RBM
  separates them (distance ≥ 4). But a *potential-aware* EMD (over the next-stage EV
  histogram) separates this pair too.
-/

noncomputable section
open Finset

namespace RBM

local notation "D" => Config.default

/-- One chance node over `n` terminal payoffs `x`. -/
def flat {n : ℕ} (x : Fin n → ℝ) : Tree := .node (List.ofFn fun i => Tree.leaf (x i))

/-- Unnormalised EMD (optimal assignment cost) between two `n`-point payoff vectors. -/
def emdCost {n : ℕ} (x y : Fin n → ℝ) : ℝ :=
  univ.inf' univ_nonempty (fun σ : Equiv.Perm (Fin n) => ∑ i, |x i - y (σ i)|)

/-- EMD / Wasserstein-1 between the uniform distributions on `x` and `y`. -/
def emd {n : ℕ} (x y : Fin n → ℝ) : ℝ := emdCost x y / n

lemma emdCost_nonneg {n : ℕ} (x y : Fin n → ℝ) : 0 ≤ emdCost x y :=
  le_inf' _ _ fun _ _ => sum_nonneg fun _ _ => abs_nonneg _

lemma paddedMin_square_abs {n : ℕ} (x y : Fin n → ℝ) (a b : Fin n → ℝ) :
    paddedMin (fun i j => |x i - y j|) a b = emdCost x y := by
  unfold paddedMin
  rw [Nat.max_self]
  unfold minAssignAt emdCost
  congr 1
  funext σ
  unfold assignCost
  refine sum_congr rfl fun i _ => ?_
  simp [padEntry, i.isLt, (σ i).isLt]

/-- **Repaired RBM on one-stage trees = n · EMD.** -/
theorem rbmR_flat {n : ℕ} (x y : Fin n → ℝ) : rbmR (flat x) (flat y) = emdCost x y := by
  unfold flat
  rw [rbmR, paddedMin_reindex _ _ _ (List.length_ofFn) (List.length_ofFn)
    (fun i j => |x i - y j|) (fun i => |x i|) (fun j => |y j|)]
  · exact paddedMin_square_abs x y _ _
  · intro i j; rw [List.get_ofFn, List.get_ofFn, rbmR]
  · intro i; rw [List.get_ofFn]; rfl
  · intro j; rw [List.get_ofFn]; rfl

/-- **Default (OCaml) RBM on one-stage trees = n · EMD.** -/
theorem rbm_flat {n : ℕ} (x y : Fin n → ℝ) : rbm D (flat x) (flat y) = emdCost x y := by
  unfold flat
  rw [rbm, paddedMin_reindex _ _ _ (List.length_ofFn) (List.length_ofFn)
    (fun i j => |x i - y j|) (fun i => phantomCost D (.leaf (x i)))
    (fun j => phantomCost D (.leaf (y j)))]
  · exact paddedMin_square_abs x y _ _
  · intro i j; rw [List.get_ofFn, List.get_ofFn, rbm]; rfl
  · intro i; rw [List.get_ofFn]
  · intro j; rw [List.get_ofFn]

theorem rbm_flat_eq_n_emd {n : ℕ} (hn : n ≠ 0) (x y : Fin n → ℝ) :
    rbm D (flat x) (flat y) = n * emd x y ∧ rbmR (flat x) (flat y) = n * emd x y := by
  have : (n : ℝ) ≠ 0 := by exact_mod_cast hn
  unfold emd
  rw [rbm_flat, rbmR_flat, mul_div_cancel₀ _ this]
  exact ⟨rfl, rfl⟩

lemma leafSumL_flat : ∀ (n : ℕ) (x : Fin n → ℝ),
    Tree.leafSumL (List.ofFn fun i => Tree.leaf (x i)) = ∑ i, x i
  | 0, x => by simp [Tree.leafSumL]
  | n + 1, x => by
      rw [List.ofFn_succ, Tree.leafSumL, leafSumL_flat n (fun i => x i.succ), Fin.sum_univ_succ]; rfl

lemma leafCountL_flat : ∀ (n : ℕ) (x : Fin n → ℝ),
    Tree.leafCountL (List.ofFn fun i => Tree.leaf (x i)) = n
  | 0, x => by simp [Tree.leafCountL]
  | n + 1, x => by
      rw [List.ofFn_succ, Tree.leafCountL, leafCountL_flat n (fun i => x i.succ)]
      simp [Tree.leafCount]; ring

theorem ev_flat {n : ℕ} (x : Fin n → ℝ) : (flat x).ev = (∑ i, x i) / n := by
  unfold Tree.ev flat
  simp only [Tree.leafCount, Tree.leafSum, leafCountL_flat, leafSumL_flat]
  split_ifs with h
  · subst h; simp
  · rfl

/-- EMD bounds the EV gap of one-stage trees; in particular EMD = 0 ⇒ equal EV. -/
theorem ev_gap_le_emd {n : ℕ} (x y : Fin n → ℝ) : |(flat x).ev - (flat y).ev| ≤ emd x y := by
  rw [ev_flat, ev_flat, ← sub_div, abs_div, Nat.abs_cast]
  unfold emd
  refine div_le_div_of_nonneg_right ?_ (Nat.cast_nonneg n)
  refine le_inf' _ _ fun σ _ => ?_
  rw [← Equiv.sum_comp σ y, ← sum_sub_distrib]
  exact abs_sum_le_sum_abs _ _

/-! ## Depth 2: identical terminal distribution, different strategic value -/

/-- Card 1 or card 2 (chance, 50/50); after it, the player picks one of two lines. -/
def T1 : Tree := .node [.node [.leaf 1, .leaf (-1)], .node [.leaf 1, .leaf (-1)]]
def T2 : Tree := .node [.node [.leaf 1, .leaf 1], .node [.leaf (-1), .leaf (-1)]]

mutual
def leaves : Tree → List ℝ
  | .leaf v => [v]
  | .node cs => leavesL cs
def leavesL : List Tree → List ℝ
  | [] => []
  | c :: cs => leaves c ++ leavesL cs
end

def x1 : Fin 4 → ℝ := ![1, -1, 1, -1]
def x2 : Fin 4 → ℝ := ![1, 1, -1, -1]

lemma leaves_T1 : leaves T1 = List.ofFn x1 := by
  simp [leaves, leavesL, T1, x1, List.ofFn_succ]
lemma leaves_T2 : leaves T2 = List.ofFn x2 := by
  simp [leaves, leavesL, T2, x2, List.ofFn_succ]

/-- The terminal payoff distributions are identical: EMD 0. -/
theorem terminal_emd_zero : emdCost x1 x2 = 0 := by
  refine le_antisymm ?_ (emdCost_nonneg _ _)
  refine (inf'_le _ (mem_univ (Equiv.swap (1 : Fin 4) 2))).trans (le_of_eq ?_)
  simp [Fin.sum_univ_four, x1, x2, Equiv.swap_apply_def]

lemma ev_T1 : T1.ev = 0 := by
  simp [T1, Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]
lemma ev_T2 : T2.ev = 0 := by
  simp [T2, Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]

mutual
/-- Chance node: uniform average of the children's decision values. -/
def cv : Tree → ℝ
  | .leaf v => v
  | .node cs => cvL cs / cs.length
def cvL : List Tree → ℝ
  | [] => 0
  | c :: cs => dv c + cvL cs
/-- Decision node: the player takes the best child. -/
def dv : Tree → ℝ
  | .leaf v => v
  | .node cs => dvL cs
def dvL : List Tree → ℝ
  | [] => 0
  | [c] => cv c
  | c :: cs => max (cv c) (dvL cs)
end

theorem value_T1 : cv T1 = 1 := by
  simp [T1, cv, cvL, dv, dvL]
theorem value_T2 : cv T2 = 0 := by
  simp [T2, cv, cvL, dv, dvL]

/-- Any abstraction that merges T1 and T2 (as every terminal-distribution abstraction may,
since their EMD is 0) misvalues at least one of them by ≥ 1/2. -/
theorem merged_value_error (v : ℝ) : 1 / 2 ≤ max |v - cv T1| |v - cv T2| := by
  rw [value_T1, value_T2]
  rcases le_total v (1/2) with h | h
  · exact le_max_of_le_left (by rw [abs_sub_comm, abs_of_nonneg (by linarith)]; linarith)
  · exact le_max_of_le_right (by rw [abs_of_nonneg (by linarith)]; linarith)

lemma rbm_inner_a : 2 ≤ rbm D (.node [.leaf 1, .leaf (-1)]) (.node [.leaf 1, .leaf 1]) := by
  rw [rbm]
  refine le_trans (le_of_eq ?_) (paddedMin_ge_rows _ _ _ rfl (fun i => if i = 0 then 0 else 2) ?_)
  · simp [Finset.sum_range_succ]
  · intro i j hi hj
    simp only [List.length_cons, List.length_nil] at hi hj
    interval_cases i <;> interval_cases j <;> simp [rbm, Config.default] <;> norm_num

lemma rbm_inner_b : 2 ≤ rbm D (.node [.leaf 1, .leaf (-1)]) (.node [.leaf (-1), .leaf (-1)]) := by
  rw [rbm]
  refine le_trans (le_of_eq ?_) (paddedMin_ge_rows _ _ _ rfl (fun i => if i = 0 then 2 else 0) ?_)
  · simp [Finset.sum_range_succ]
  · intro i j hi hj
    simp only [List.length_cons, List.length_nil] at hi hj
    interval_cases i <;> interval_cases j <;> simp [rbm, Config.default] <;> norm_num

/-- The default (OCaml) RBM separates T1 and T2. -/
theorem rbm_T1_T2 : 4 ≤ rbm D T1 T2 := by
  unfold T1 T2
  rw [rbm]
  refine le_trans (le_of_eq ?_) (paddedMin_ge_rows _ _ _ rfl (fun _ => 2) ?_)
  · simp [Finset.sum_range_succ]; norm_num
  · intro i j hi hj
    simp only [List.length_cons, List.length_nil] at hi hj
    interval_cases i <;> interval_cases j <;> simp only [List.get] <;>
      first | exact rbm_inner_a | exact rbm_inner_b

/-- The repaired RBM separates T1 and T2 (child leaf-sums 0,0 vs 2,−2). -/
theorem rbmR_T1_T2 : 4 ≤ rbmR T1 T2 := by
  unfold T1 T2
  rw [rbmR]
  refine le_trans (le_of_eq ?_) (paddedMin_ge_rows _ _ _ rfl (fun _ => 2) ?_)
  · simp [Finset.sum_range_succ]; norm_num
  · intro i j hi hj
    simp only [List.length_cons, List.length_nil] at hi hj
    interval_cases i <;> interval_cases j <;> simp only [List.get] <;>
    · refine le_trans (le_of_eq ?_) (leafSum_lip _ _)
      simp [Tree.leafSum, Tree.leafSumL]; norm_num

/-- **Terminal-distribution EMD is blind, RBM is not.** Same leaf multiset, EMD 0, same EV,
different game value (1 vs 0), and both RBM variants put the trees ≥ 4 apart. -/
theorem emd_blind_rbm_separates :
    leaves T1 = List.ofFn x1 ∧ leaves T2 = List.ofFn x2 ∧ emdCost x1 x2 = 0 ∧
    T1.ev = T2.ev ∧ cv T1 ≠ cv T2 ∧ 0 < rbm D T1 T2 ∧ 0 < rbmR T1 T2 := by
  refine ⟨leaves_T1, leaves_T2, terminal_emd_zero, by rw [ev_T1, ev_T2], ?_, ?_, ?_⟩
  · rw [value_T1, value_T2]; norm_num
  · linarith [rbm_T1_T2]
  · linarith [rbmR_T1_T2]

/-- …but *potential-aware* EMD (EMD over the next-stage EV histogram, as in modern poker
abstraction) also separates them: child EVs are (0,0) vs (1,−1). -/
theorem potential_aware_emd_separates :
    (Tree.node [.leaf 1, .leaf (-1)]).ev = 0 ∧ (Tree.node [.leaf 1, .leaf 1]).ev = 1 ∧
    (Tree.node [.leaf (-1), .leaf (-1)]).ev = -1 ∧
    2 ≤ emdCost (![0, 0] : Fin 2 → ℝ) ![1, -1] := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · simp [Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]
  · simp [Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]
  · simp [Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]
  · refine le_inf' _ _ fun σ _ => ?_
    have : ∑ i, |(![0, 0] : Fin 2 → ℝ) i - (![1, -1] : Fin 2 → ℝ) (σ i)|
        = ∑ i, |(![1, -1] : Fin 2 → ℝ) (σ i)| := by
      refine sum_congr rfl fun i _ => ?_
      fin_cases i <;> simp [abs_neg]
    rw [this, Equiv.sum_comp σ (fun j => |(![1, -1] : Fin 2 → ℝ) j|)]
    simp [Fin.sum_univ_two]; norm_num

end RBM
