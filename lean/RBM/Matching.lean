import Mathlib

/-!
# Padded min-cost perfect matching (the spec of `Hungarian.solve_rectangular`)

Carmelo's `lib/hungarian.ml` pads an `m × n` cost matrix `W` to a square
`max m n × max m n` matrix: a real row `i` against a padding column costs
`a i` (`phantom_cost_row`), a padding row against a real column `j` costs
`b j` (`phantom_cost_col`), and padding-vs-padding costs `0`. It then returns
the cost of a minimum-cost perfect matching (Kuhn–Munkres). We model the
*specification* of that routine: the minimum over all permutations.
-/

noncomputable section
open Finset

namespace RBM

variable {m n : ℕ}

/-- Entry `(i, j)` of the padded square cost matrix (indices as naturals). -/
def padEntry (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ) (i j : ℕ) : ℝ :=
  if hi : i < m then (if hj : j < n then W ⟨i, hi⟩ ⟨j, hj⟩ else a ⟨i, hi⟩)
  else (if hj : j < n then b ⟨j, hj⟩ else 0)

/-- Cost of the perfect matching `σ` on a `K × K` padding. -/
def assignCost (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ) (K : ℕ)
    (σ : Equiv.Perm (Fin K)) : ℝ :=
  ∑ i : Fin K, padEntry W a b (i : ℕ) ((σ i : Fin K) : ℕ)

/-- Optimal perfect-matching cost on a `K × K` padding. -/
def minAssignAt (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ) (K : ℕ) : ℝ :=
  univ.inf' univ_nonempty (assignCost W a b K)

/-- Exactly what `Hungarian.solve_rectangular` returns: pad to `max m n`. -/
def paddedMin (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ) : ℝ :=
  minAssignAt W a b (max m n)

variable (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ)

lemma minAssignAt_le (K : ℕ) (σ : Equiv.Perm (Fin K)) :
    minAssignAt W a b K ≤ assignCost W a b K σ :=
  inf'_le _ (mem_univ σ)

lemma exists_opt (K : ℕ) : ∃ σ : Equiv.Perm (Fin K), minAssignAt W a b K = assignCost W a b K σ := by
  obtain ⟨σ, -, h⟩ := exists_mem_eq_inf' (univ_nonempty (α := Equiv.Perm (Fin K))) (assignCost W a b K)
  exact ⟨σ, h⟩

lemma padEntry_nonneg (hW : ∀ i j, 0 ≤ W i j) (ha : ∀ i, 0 ≤ a i) (hb : ∀ j, 0 ≤ b j) (i j : ℕ) :
    0 ≤ padEntry W a b i j := by
  unfold padEntry
  split_ifs
  · exact hW _ _
  · exact ha _
  · exact hb _
  · exact le_rfl

lemma minAssignAt_nonneg (hW : ∀ i j, 0 ≤ W i j) (ha : ∀ i, 0 ≤ a i) (hb : ∀ j, 0 ≤ b j) (K : ℕ) :
    0 ≤ minAssignAt W a b K :=
  le_inf' _ _ fun σ _ => sum_nonneg fun i _ => padEntry_nonneg W a b hW ha hb _ _

/-- The matching value is nonnegative when all costs are. -/
theorem paddedMin_nonneg (hW : ∀ i j, 0 ≤ W i j) (ha : ∀ i, 0 ≤ a i) (hb : ∀ j, 0 ≤ b j) :
    0 ≤ paddedMin W a b :=
  minAssignAt_nonneg W a b hW ha hb _

/-- Upper bound by the identity assignment. -/
lemma paddedMin_le_id : paddedMin W a b ≤ ∑ i ∈ range (max m n), padEntry W a b i i := by
  refine (minAssignAt_le W a b _ 1).trans (le_of_eq ?_)
  unfold assignCost
  simpa using Fin.sum_univ_eq_sum_range (fun i => padEntry W a b i i) (max m n)

/-- Zero diagonal ⇒ matching value `0` (used for `d(T,T) = 0`). -/
theorem paddedMin_diag_zero (W : Fin m → Fin m → ℝ) (a b : Fin m → ℝ) (hW0 : ∀ i, W i i = 0)
    (hW : ∀ i j, 0 ≤ W i j) (ha : ∀ i, 0 ≤ a i) (hb : ∀ j, 0 ≤ b j) :
    paddedMin W a b = 0 := by
  refine le_antisymm ((paddedMin_le_id W a b).trans (le_of_eq ?_)) (paddedMin_nonneg W a b hW ha hb)
  refine sum_eq_zero fun i hi => ?_
  have : i < m := by simpa using hi
  simp [padEntry, this, hW0]

/-! ## Symmetry (transposition) -/

lemma padEntry_transpose (i j : ℕ) :
    padEntry (fun j i => W i j) b a j i = padEntry W a b i j := by
  unfold padEntry
  by_cases hi : i < m <;> by_cases hj : j < n <;> simp [hi, hj]

lemma minAssignAt_transpose (K : ℕ) :
    minAssignAt (fun j i => W i j) b a K = minAssignAt W a b K := by
  apply le_antisymm
  · refine le_inf' _ _ fun σ _ => (minAssignAt_le _ _ _ K σ⁻¹).trans (le_of_eq ?_)
    unfold assignCost
    exact (Fintype.sum_equiv σ _ _ (fun i => by simp [padEntry_transpose])).symm
  · refine le_inf' _ _ fun σ _ => (minAssignAt_le _ _ _ K σ⁻¹).trans (le_of_eq ?_)
    unfold assignCost
    exact (Fintype.sum_equiv σ _ _ (fun i => by simp [padEntry_transpose])).symm

/-- Transposing the instance (swapping sides) does not change the optimum. -/
theorem paddedMin_transpose :
    paddedMin (fun j i => W i j) b a = paddedMin W a b := by
  unfold paddedMin
  rw [Nat.max_comm]
  exact minAssignAt_transpose W a b _

/-! ## Changing the padding size -/

/-- Extend a permutation of `Fin K` to `Fin (K+1)` fixing the last point. -/
def extendPerm {K : ℕ} (σ : Equiv.Perm (Fin K)) : Equiv.Perm (Fin (K + 1)) :=
  (finSuccEquivLast (n := K)).symm.permCongr (Equiv.optionCongr σ)

@[simp] lemma extendPerm_castSucc {K : ℕ} (σ : Equiv.Perm (Fin K)) (i : Fin K) :
    extendPerm σ i.castSucc = (σ i).castSucc := by
  simp [extendPerm, Equiv.permCongr_apply]

@[simp] lemma extendPerm_last {K : ℕ} (σ : Equiv.Perm (Fin K)) :
    extendPerm σ (Fin.last K) = Fin.last K := by
  simp [extendPerm, Equiv.permCongr_apply]

lemma padEntry_far {K : ℕ} (hK : max m n ≤ K) : padEntry W a b K K = 0 := by
  have h1 : ¬ K < m := by omega
  have h2 : ¬ K < n := by omega
  simp [padEntry, h1, h2]

/-- Adding one more phantom–phantom pair never increases the optimum. -/
lemma minAssignAt_succ_le {K : ℕ} (hK : max m n ≤ K) :
    minAssignAt W a b (K + 1) ≤ minAssignAt W a b K := by
  refine le_inf' _ _ fun σ _ => (minAssignAt_le W a b _ (extendPerm σ)).trans (le_of_eq ?_)
  unfold assignCost
  rw [Fin.sum_univ_castSucc]
  simp [padEntry_far W a b hK]

lemma minAssignAt_add_le {K : ℕ} (hK : max m n ≤ K) (d : ℕ) :
    minAssignAt W a b (K + d) ≤ minAssignAt W a b K := by
  induction d with
  | zero => simp
  | succ d ih => exact (minAssignAt_succ_le W a b (le_trans hK (Nat.le_add_right K d))).trans ih

/-- Restrict a permutation of `Fin (K+1)` fixing the last point to `Fin K`. -/
def restrictPerm {K : ℕ} (σ : Equiv.Perm (Fin (K + 1))) (h : σ (Fin.last K) = Fin.last K) :
    Equiv.Perm (Fin K) where
  toFun i := (σ i.castSucc).castPred (by
    intro h'; rw [← h] at h'; exact Fin.castSucc_ne_last i (σ.injective h'))
  invFun i := (σ⁻¹ i.castSucc).castPred (by
    intro h'; rw [Equiv.Perm.inv_eq_iff_eq, h] at h'; exact Fin.castSucc_ne_last i h')
  left_inv i := by simp
  right_inv i := by simp

lemma padEntry_split {K : ℕ} (hK : max m n ≤ K) (hPT : ∀ i j, W i j ≤ a i + b j) (i j : ℕ) :
    padEntry W a b i j ≤ padEntry W a b i K + padEntry W a b K j := by
  have h1 : ¬ K < m := by omega
  have h2 : ¬ K < n := by omega
  unfold padEntry
  by_cases hi : i < m <;> by_cases hj : j < n <;> simp [hi, hj, h1, h2, hPT]

/-- With the *phantom triangle property* `W i j ≤ a i + b j`, adding a
phantom–phantom pair does not *decrease* the optimum either. -/
lemma minAssignAt_le_succ {K : ℕ} (hK : max m n ≤ K) (hPT : ∀ i j, W i j ≤ a i + b j) :
    minAssignAt W a b K ≤ minAssignAt W a b (K + 1) := by
  refine le_inf' _ _ fun σ _ => ?_
  obtain ⟨σ', hfix, hle⟩ : ∃ σ' : Equiv.Perm (Fin (K + 1)), σ' (Fin.last K) = Fin.last K ∧
      assignCost W a b (K + 1) σ' ≤ assignCost W a b (K + 1) σ := by
    by_cases h : σ (Fin.last K) = Fin.last K
    · exact ⟨σ, h, le_rfl⟩
    · refine ⟨Equiv.swap (σ (Fin.last K)) (Fin.last K) * σ, by simp, ?_⟩
      set j0 := σ (Fin.last K)
      set i0 := σ⁻¹ (Fin.last K)
      have hi0 : σ i0 = Fin.last K := by simp [i0]
      have hne : i0 ≠ Fin.last K := by
        intro e; rw [e] at hi0; exact h hi0
      have key : assignCost W a b (K + 1) (Equiv.swap j0 (Fin.last K) * σ) - assignCost W a b (K + 1) σ
          = (padEntry W a b i0 j0 - padEntry W a b i0 K) + (padEntry W a b K K - padEntry W a b K j0) := by
        unfold assignCost
        rw [← Finset.sum_sub_distrib, Fintype.sum_eq_add i0 (Fin.last K) hne]
        · simp [hi0, j0]
        · rintro x ⟨hx1, hx2⟩
          have h3 : σ x ≠ j0 := fun e => hx2 (σ.injective e)
          have h4 : σ x ≠ Fin.last K := by
            intro e; apply hx1; show x = σ⁻¹ (Fin.last K); rw [← e]; simp
          simp [Equiv.swap_apply_of_ne_of_ne h3 h4]
      have hs := padEntry_split W a b hK hPT i0 j0
      have hz := padEntry_far W a b hK
      linarith
  refine (minAssignAt_le W a b K (restrictPerm σ' hfix)).trans (le_trans (le_of_eq ?_) hle)
  unfold assignCost
  rw [Fin.sum_univ_castSucc]
  simp [restrictPerm, hfix, padEntry_far W a b hK]

lemma minAssignAt_le_add {K : ℕ} (hK : max m n ≤ K) (hPT : ∀ i j, W i j ≤ a i + b j) (d : ℕ) :
    minAssignAt W a b K ≤ minAssignAt W a b (K + d) := by
  induction d with
  | zero => simp
  | succ d ih => exact ih.trans (minAssignAt_le_succ W a b (le_trans hK (Nat.le_add_right K d)) hPT)

/-- Under the phantom triangle property, padding to any `K ≥ max m n` gives the same value. -/
theorem paddedMin_eq_minAssignAt {K : ℕ} (hK : max m n ≤ K) (hPT : ∀ i j, W i j ≤ a i + b j) :
    paddedMin W a b = minAssignAt W a b K := by
  obtain ⟨d, rfl⟩ := Nat.exists_eq_add_of_le hK
  exact le_antisymm (minAssignAt_le_add W a b le_rfl hPT d) (minAssignAt_add_le W a b le_rfl d)

/-! ## Triangle inequality for the matching layer -/

section Triangle
variable {p q r : ℕ} (W12 : Fin p → Fin q → ℝ) (W23 : Fin q → Fin r → ℝ) (W13 : Fin p → Fin r → ℝ)
  (α : Fin p → ℝ) (β : Fin q → ℝ) (γ : Fin r → ℝ)

lemma padEntry_triangle
    (h1 : ∀ i j l, W13 i l ≤ W12 i j + W23 j l)
    (h2 : ∀ i j, α i ≤ W12 i j + β j)
    (h3 : ∀ j l, γ l ≤ β j + W23 j l)
    (h4 : ∀ i l, W13 i l ≤ α i + γ l)
    (hβ : ∀ j, 0 ≤ β j) (i j l : ℕ) :
    padEntry W13 α γ i l ≤ padEntry W12 α β i j + padEntry W23 β γ j l := by
  unfold padEntry
  by_cases hi : i < p <;> by_cases hj : j < q <;> by_cases hl : l < r <;>
    simp only [hi, hj, hl, ↓reduceDIte]
  · exact h1 _ _ _
  · exact h2 _ _
  · exact h4 _ _
  · simp
  · exact h3 _ _
  · linarith [hβ ⟨j, hj⟩]
  · simp
  · simp

lemma minAssignAt_triangle
    (h1 : ∀ i j l, W13 i l ≤ W12 i j + W23 j l)
    (h2 : ∀ i j, α i ≤ W12 i j + β j)
    (h3 : ∀ j l, γ l ≤ β j + W23 j l)
    (h4 : ∀ i l, W13 i l ≤ α i + γ l)
    (hβ : ∀ j, 0 ≤ β j) (K : ℕ) :
    minAssignAt W13 α γ K ≤ minAssignAt W12 α β K + minAssignAt W23 β γ K := by
  obtain ⟨σ, hσ⟩ := exists_opt W12 α β K
  obtain ⟨τ, hτ⟩ := exists_opt W23 β γ K
  rw [hσ, hτ]
  refine (minAssignAt_le W13 α γ K (σ.trans τ)).trans ?_
  unfold assignCost
  rw [← Equiv.sum_comp σ (fun j : Fin K => padEntry W23 β γ (j : ℕ) ((τ j : Fin K) : ℕ)), ← sum_add_distrib]
  exact sum_le_sum fun i _ => padEntry_triangle W12 W23 W13 α β γ h1 h2 h3 h4 hβ _ _ _

/-- **Matching-layer triangle inequality** (three instances padded to three different sizes). -/
theorem paddedMin_triangle
    (h1 : ∀ i j l, W13 i l ≤ W12 i j + W23 j l)
    (h2 : ∀ i j, α i ≤ W12 i j + β j)
    (h3 : ∀ j l, γ l ≤ β j + W23 j l)
    (h4 : ∀ i l, W13 i l ≤ α i + γ l)
    (hβ : ∀ j, 0 ≤ β j) :
    paddedMin W13 α γ ≤ paddedMin W12 α β + paddedMin W23 β γ := by
  set K := max (max p q) r
  rw [paddedMin_eq_minAssignAt W13 α γ (K := K) (by omega) h4]
  refine (minAssignAt_triangle W12 W23 W13 α β γ h1 h2 h3 h4 hβ K).trans (add_le_add ?_ ?_)
  · obtain ⟨d, hd⟩ := Nat.exists_eq_add_of_le (show max p q ≤ K by omega)
    rw [hd]; exact minAssignAt_add_le W12 α β le_rfl d
  · obtain ⟨d, hd⟩ := Nat.exists_eq_add_of_le (show max q r ≤ K by omega)
    rw [hd]; exact minAssignAt_add_le W23 β γ le_rfl d

end Triangle

/-! ## Small-instance evaluation helpers -/

lemma paddedMin_one_one (hm : m = 1) (hn : n = 1) :
    paddedMin W a b = W ⟨0, by omega⟩ ⟨0, by omega⟩ := by
  subst hm hn
  show univ.inf' univ_nonempty (assignCost W a b 1) = _
  have : assignCost W a b 1 = fun _ => W 0 0 := by
    funext σ
    simp [assignCost, padEntry]
  rw [this, inf'_const]
  rfl

lemma paddedMin_right_empty (hn : n = 0) :
    paddedMin W a b = ∑ i, a i := by
  subst hn
  unfold paddedMin
  rw [Nat.max_zero]
  unfold minAssignAt
  have : assignCost W a b m = fun _ => ∑ i, a i := by
    funext σ
    simp [assignCost, padEntry, Fin.is_lt]
  rw [this, inf'_const]

end RBM
