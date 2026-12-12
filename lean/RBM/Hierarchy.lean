import RBM.VsEMD
import RBM.ValueBound

/-!
# Depth 3: blind to terminal EMD *and* 1-step potential-aware EMD, but not to RBM

`U1 = Node [T1, T1]`, `U2 = Node [T2, T2]` with `T1 = [[1,-1],[1,-1]]`, `T2 = [[1,1],[-1,-1]]`
(chance → chance → decision):
* identical terminal leaf distribution (terminal EMD 0),
* identical depth-1 child-EV multiset {0, 0} (1-step potential-aware EMD 0),
* `rbmR U1 U2 ≥ 8` and default `rbm U1 U2 ≥ 8`,
* Bellman values 4 vs 2, so any EMD/PA-EMD-based merge misvalues one state by ≥ 1.
The 2-step summary (grandchild EVs {0,0,0,0} vs {1,-1,1,-1}) does see the difference: the
`k`-step summary is blind at depth `k+2` (nest the construction once more for each extra
level), whereas `rbmR` compares every level.
-/

noncomputable section
open Finset

namespace RBM

local notation "D" => Config.default

lemma emdCost_self {n : ℕ} (x : Fin n → ℝ) : emdCost x x = 0 :=
  le_antisymm ((inf'_le _ (mem_univ 1)).trans (le_of_eq (by simp))) (emdCost_nonneg _ _)

lemma emdCost_zero_of_perm {n : ℕ} (x y : Fin n → ℝ) (σ : Equiv.Perm (Fin n))
    (h : ∀ i, x i = y (σ i)) : emdCost x y = 0 :=
  le_antisymm ((inf'_le _ (mem_univ σ)).trans (le_of_eq (by simp [h]))) (emdCost_nonneg _ _)

lemma emdCost_zero_left {n : ℕ} (y : Fin n → ℝ) : emdCost (fun _ => 0) y = ∑ j, |y j| := by
  refine le_antisymm ((inf'_le _ (mem_univ 1)).trans (le_of_eq (by simp))) ?_
  refine le_inf' _ _ fun σ _ => le_of_eq ?_
  rw [← Equiv.sum_comp σ (fun j => |y j|)]
  simp

def U1 : Tree := .node [T1, T1]
def U2 : Tree := .node [T2, T2]

/-! ### Terminal distribution -/

def y1 : Fin 8 → ℝ := ![1, -1, 1, -1, 1, -1, 1, -1]
def y2 : Fin 8 → ℝ := ![1, 1, -1, -1, 1, 1, -1, -1]

lemma leaves_U1 : leaves U1 = List.ofFn y1 := by
  simp [leaves, leavesL, U1, T1, y1, List.ofFn_succ]
lemma leaves_U2 : leaves U2 = List.ofFn y2 := by
  simp [leaves, leavesL, U2, T2, y2, List.ofFn_succ]

theorem U_terminal_emd_zero : emdCost y1 y2 = 0 := by
  refine emdCost_zero_of_perm y1 y2 (Equiv.swap 1 2 * Equiv.swap 5 6) fun i => ?_
  fin_cases i <;> simp [y1, y2, Equiv.swap_apply_def]

/-! ### 1-step potential-aware EMD (distribution of child EVs) -/

/-- EMD between the child-EV vectors of two nodes with equally many children. -/
def paEMD1 (cs ds : List Tree) (h : cs.length = ds.length) : ℝ :=
  emdCost (fun i : Fin cs.length => (cs.get i).ev) (fun i => (ds.get (Fin.cast h i)).ev)

theorem U_paEMD1_zero : paEMD1 [T1, T1] [T2, T2] rfl = 0 := by
  unfold paEMD1
  have e1 : (fun i : Fin [T1, T1].length => ([T1, T1].get i).ev) = fun _ => 0 := by
    funext i; fin_cases i <;> simp [ev_T1]
  have e2 : (fun i : Fin [T1, T1].length => ([T2, T2].get (Fin.cast rfl i)).ev) = fun _ => 0 := by
    funext i; fin_cases i <;> simp [ev_T2]
  rw [e1, e2]
  exact emdCost_self _

/-- The 2-step summary (grandchild EVs) separates them — the hierarchy moves one level. -/
theorem U_paEMD2_pos : emdCost (fun _ : Fin 4 => (0 : ℝ)) ![1, -1, 1, -1] = 4 := by
  rw [emdCost_zero_left]; simp [Fin.sum_univ_four]; norm_num

lemma grandchild_evs :
    (Tree.node [.leaf 1, .leaf (-1)]).ev = 0 ∧ (Tree.node [.leaf 1, .leaf 1]).ev = 1 ∧
    (Tree.node [.leaf (-1), .leaf (-1)]).ev = -1 :=
  ⟨potential_aware_emd_separates.1, potential_aware_emd_separates.2.1,
    potential_aware_emd_separates.2.2.1⟩

/-! ### RBM separates -/

theorem rbmR_U1_U2 : 8 ≤ rbmR U1 U2 := by
  unfold U1 U2
  rw [rbmR]
  refine le_trans (le_of_eq ?_) (paddedMin_ge_rows _ _ _ rfl (fun _ => 4) ?_)
  · simp [Finset.sum_range_succ]; norm_num
  · intro i j hi hj
    simp only [List.length_cons, List.length_nil] at hi hj
    interval_cases i <;> interval_cases j <;> exact rbmR_T1_T2

theorem rbm_U1_U2 : 8 ≤ rbm D U1 U2 := by
  unfold U1 U2
  rw [rbm]
  refine le_trans (le_of_eq ?_) (paddedMin_ge_rows _ _ _ rfl (fun _ => 4) ?_)
  · simp [Finset.sum_range_succ]; norm_num
  · intro i j hi hj
    simp only [List.length_cons, List.length_nil] at hi hj
    interval_cases i <;> interval_cases j <;> exact rbm_T1_T2

/-! ### Strategic values differ -/

/-- chance (depth 0) → chance (depth 1) → decision with outside option (depth 2). -/
def ops3 : ℕ → Kind := fun d => if d < 2 then .chance else .maxP

theorem val_U1 : val ops3 0 U1 = 4 := by
  simp [U1, T1, val, valL, comb, ops3]; norm_num
theorem val_U2 : val ops3 0 U2 = 2 := by
  simp [U2, T2, val, valL, comb, ops3]; norm_num

theorem U_merged_value_error (v : ℝ) : 1 ≤ max |v - val ops3 0 U1| |v - val ops3 0 U2| := by
  rw [val_U1, val_U2]
  rcases le_total v 3 with h | h
  · exact le_max_of_le_left (by rw [abs_sub_comm, abs_of_nonneg (by linarith)]; linarith)
  · exact le_max_of_le_right (by rw [abs_of_nonneg (by linarith)]; linarith)

/-- **Depth-3 separation theorem.** -/
theorem depth3_separation :
    leaves U1 = List.ofFn y1 ∧ leaves U2 = List.ofFn y2 ∧ emdCost y1 y2 = 0 ∧
    paEMD1 [T1, T1] [T2, T2] rfl = 0 ∧ U1.ev = U2.ev ∧
    0 < rbmR U1 U2 ∧ 0 < rbm D U1 U2 ∧ val ops3 0 U1 ≠ val ops3 0 U2 := by
  refine ⟨leaves_U1, leaves_U2, U_terminal_emd_zero, U_paEMD1_zero, ?_, ?_, ?_, ?_⟩
  · simp [U1, U2, T1, T2, Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]
  · linarith [rbmR_U1_U2]
  · linarith [rbm_U1_U2]
  · rw [val_U1, val_U2]; norm_num

end RBM
