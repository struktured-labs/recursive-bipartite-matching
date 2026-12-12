import RBM.Matching

/-! Extra lemmas about `paddedMin` used by the repaired metric, merge and EMD files. -/

noncomputable section
open Finset

namespace RBM

variable {m n : ℕ} (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ)

lemma paddedMin_left_empty (hm : m = 0) : paddedMin W a b = ∑ j, b j := by
  rw [← paddedMin_transpose W a b]
  exact paddedMin_right_empty _ _ _ hm

lemma padEntry_mono (W' : Fin m → Fin n → ℝ) (hW : ∀ i j, W i j ≤ W' i j) (i j : ℕ) :
    padEntry W a b i j ≤ padEntry W' a b i j := by
  unfold padEntry; split_ifs <;> first | exact hW _ _ | exact le_rfl

/-- Monotonicity of the optimum in the pair costs. -/
lemma paddedMin_mono (W' : Fin m → Fin n → ℝ) (hW : ∀ i j, W i j ≤ W' i j) :
    paddedMin W a b ≤ paddedMin W' a b := by
  unfold paddedMin minAssignAt
  refine le_inf' _ _ fun σ _ => (inf'_le _ (mem_univ σ)).trans ?_
  exact sum_le_sum fun i _ => padEntry_mono W a b W' hW _ _

/-- Row lower bound for square instances. -/
lemma paddedMin_ge_rows (hmn : m = n) (r : ℕ → ℝ)
    (hr : ∀ i j (hi : i < m) (hj : j < n), r i ≤ W ⟨i, hi⟩ ⟨j, hj⟩) :
    ∑ i ∈ range m, r i ≤ paddedMin W a b := by
  subst hmn
  unfold paddedMin
  rw [Nat.max_self]
  unfold minAssignAt
  refine le_inf' _ _ fun σ _ => ?_
  rw [← Fin.sum_univ_eq_sum_range]
  unfold assignCost
  refine sum_le_sum fun i _ => ?_
  simpa [padEntry, i.isLt, (σ i).isLt] using hr i (σ i) i.isLt (σ i).isLt

/-- Reindexing along equal sizes. -/
lemma paddedMin_reindex {m' n' : ℕ} (hm : m = m') (hn : n = n') (W' : Fin m' → Fin n' → ℝ)
    (a' : Fin m' → ℝ) (b' : Fin n' → ℝ)
    (hW : ∀ i j, W i j = W' (Fin.cast hm i) (Fin.cast hn j))
    (ha : ∀ i, a i = a' (Fin.cast hm i)) (hb : ∀ j, b j = b' (Fin.cast hn j)) :
    paddedMin W a b = paddedMin W' a' b' := by
  subst hm hn
  have e1 : W = W' := funext fun i => funext fun j => by simpa using hW i j
  have e2 : a = a' := funext fun i => by simpa using ha i
  have e3 : b = b' := funext fun j => by simpa using hb j
  rw [e1, e2, e3]

/-- A signed potential that is 1-Lipschitz for every matched/phantom pair has its
total difference bounded by the matching optimum. -/
lemma abs_sum_sub_le_paddedMin (f : Fin m → ℝ) (g : Fin n → ℝ)
    (h1 : ∀ i j, |f i - g j| ≤ W i j) (h2 : ∀ i, |f i| ≤ a i) (h3 : ∀ j, |g j| ≤ b j) :
    |∑ i, f i - ∑ j, g j| ≤ paddedMin W a b := by
  set K := max m n
  let F : ℕ → ℝ := fun i => if h : i < m then f ⟨i, h⟩ else 0
  let G : ℕ → ℝ := fun j => if h : j < n then g ⟨j, h⟩ else 0
  have hF : ∑ i, f i = ∑ i : Fin K, F i := by
    rw [Fin.sum_univ_eq_sum_range F K]
    have : ∑ i, f i = ∑ i ∈ range m, F i := by
      rw [← Fin.sum_univ_eq_sum_range F m]
      exact sum_congr rfl fun i _ => by simp [F, i.isLt]
    rw [this]
    exact sum_subset (range_subset_range.mpr (by omega)) fun i _ hi => by
      simp only [mem_range] at hi; simp [F, hi]
  have hG : ∑ j, g j = ∑ j : Fin K, G j := by
    rw [Fin.sum_univ_eq_sum_range G K]
    have : ∑ j, g j = ∑ j ∈ range n, G j := by
      rw [← Fin.sum_univ_eq_sum_range G n]
      exact sum_congr rfl fun j _ => by simp [G, j.isLt]
    rw [this]
    exact sum_subset (range_subset_range.mpr (by omega)) fun j _ hj => by
      simp only [mem_range] at hj; simp [G, hj]
  have hpt : ∀ i j : ℕ, |F i - G j| ≤ padEntry W a b i j := by
    intro i j
    by_cases hi : i < m <;> by_cases hj : j < n <;> simp [F, G, padEntry, hi, hj, h1, h2, h3]
  unfold paddedMin minAssignAt
  refine le_inf' _ _ fun σ _ => ?_
  rw [hF, hG, ← Equiv.sum_comp σ (fun j : Fin K => G j), ← sum_sub_distrib]
  exact (abs_sum_le_sum_abs _ _).trans (sum_le_sum fun i _ => hpt _ _)

end RBM
