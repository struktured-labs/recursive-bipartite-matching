import RBM.MatchingExtra

/-! Matching-layer lemmas for definiteness, pruning and value bounds. -/

noncomputable section
open Finset

namespace RBM

section
variable {m n : ℕ}

lemma padEntry_succ_succ (W : Fin (m + 1) → Fin (n + 1) → ℝ) (a : Fin (m + 1) → ℝ)
    (b : Fin (n + 1) → ℝ) (i j : ℕ) :
    padEntry W a b (i + 1) (j + 1) =
      padEntry (fun i j => W i.succ j.succ) (fun i => a i.succ) (fun j => b j.succ) i j := by
  unfold padEntry
  by_cases hi : i < m <;> by_cases hj : j < n <;> simp [hi, hj]

/-- Pairing the two first children and matching the rest optimally. -/
lemma paddedMin_cons_le (W : Fin (m + 1) → Fin (n + 1) → ℝ) (a : Fin (m + 1) → ℝ)
    (b : Fin (n + 1) → ℝ) :
    paddedMin W a b ≤ W 0 0 +
      paddedMin (fun i j => W i.succ j.succ) (fun i => a i.succ) (fun j => b j.succ) := by
  obtain ⟨σ, hσ⟩ := exists_opt (fun i j => W i.succ j.succ) (fun i => a i.succ)
    (fun j => b j.succ) (max m n)
  unfold paddedMin
  rw [hσ, show max (m + 1) (n + 1) = max m n + 1 from Nat.succ_max_succ m n]
  refine (minAssignAt_le W a b _ (Equiv.Perm.decomposeFin.symm (0, σ))).trans (le_of_eq ?_)
  unfold assignCost
  rw [Fin.sum_univ_succ]
  congr 1
  · simp [padEntry]
  all_goals
    refine sum_congr rfl fun i _ => ?_
    simp only [Equiv.Perm.decomposeFin_symm_apply_succ, Equiv.swap_self, Equiv.refl_apply,
      Fin.val_succ]
    exact padEntry_succ_succ W a b _ _

lemma padEntry_succ_row (W : Fin (m + 1) → Fin n → ℝ) (a : Fin (m + 1) → ℝ) (b : Fin n → ℝ)
    (i j : ℕ) :
    padEntry W a b (i + 1) j = padEntry (fun i j => W i.succ j) (fun i => a i.succ) b i j := by
  unfold padEntry
  by_cases hi : i < m <;> by_cases hj : j < n <;> simp [hi, hj]

/-- Sending the first row to a phantom column and matching the rest optimally
(needs the phantom triangle property so the padding size can grow). -/
lemma paddedMin_cons_row_le (W : Fin (m + 1) → Fin n → ℝ) (a : Fin (m + 1) → ℝ) (b : Fin n → ℝ)
    (hPT : ∀ i j, W i j ≤ a i + b j) :
    paddedMin W a b ≤ a 0 + paddedMin (fun i j => W i.succ j) (fun i => a i.succ) b := by
  set K := max m n
  obtain ⟨σ, hσ⟩ := exists_opt (fun i j => W i.succ j) (fun i => a i.succ) b K
  rw [paddedMin_eq_minAssignAt W a b (K := K + 1) (by omega) hPT]
  unfold paddedMin
  rw [hσ]
  let ρ : Equiv.Perm (Fin (K + 1)) := (finRotate (K + 1)).symm.trans (extendPerm σ)
  have h0 : ρ 0 = Fin.last K := by
    simp only [ρ, Equiv.trans_apply]
    rw [show (finRotate (K + 1)).symm 0 = Fin.last K by
      rw [Equiv.symm_apply_eq]; exact finRotate_last.symm]
    exact extendPerm_last σ
  have hs : ∀ i : Fin K, ρ i.succ = (σ i).castSucc := by
    intro i
    simp only [ρ, Equiv.trans_apply]
    rw [show (finRotate (K + 1)).symm i.succ = i.castSucc by
      rw [Equiv.symm_apply_eq]; simp]
    exact extendPerm_castSucc σ i
  refine (minAssignAt_le W a b _ ρ).trans (le_of_eq ?_)
  unfold assignCost
  rw [Fin.sum_univ_succ, h0]
  congr 1
  · have : ¬ K < n := by omega
    simp [padEntry, this]
  · refine sum_congr rfl fun i _ => ?_
    rw [hs i, Fin.val_succ, Fin.val_castSucc]
    exact padEntry_succ_row W a b _ _

/-- An explicit bijection bounds the optimum (square case). -/
lemma paddedMin_le_of_equiv (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ)
    (e : Fin m ≃ Fin n) : paddedMin W a b ≤ ∑ i, W i (e i) := by
  have hmn : m = n := Fin.equiv_iff_eq.mp ⟨e⟩
  subst hmn
  unfold paddedMin
  rw [Nat.max_self]
  refine (minAssignAt_le W a b m e).trans (le_of_eq ?_)
  unfold assignCost
  exact sum_congr rfl fun i _ => by simp [padEntry, i.isLt, (e i).isLt]

/-- Zero optimum with strictly positive phantoms forces a perfect zero-cost bijection. -/
lemma paddedMin_eq_zero_extract (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ)
    (hW : ∀ i j, 0 ≤ W i j) (ha : ∀ i, 0 < a i) (hb : ∀ j, 0 < b j)
    (h0 : paddedMin W a b = 0) : ∃ e : Fin m ≃ Fin n, ∀ i, W i (e i) = 0 := by
  set K := max m n
  obtain ⟨σ, hσ⟩ := exists_opt W a b K
  have hz : ∀ i : Fin K, padEntry W a b (i : ℕ) ((σ i : Fin K) : ℕ) = 0 := by
    have hsum : ∑ i : Fin K, padEntry W a b (i : ℕ) ((σ i : Fin K) : ℕ) = 0 := by
      have := hσ; unfold paddedMin at h0; rw [h0] at this; unfold assignCost at this
      exact this.symm
    have hnn : ∀ i ∈ (univ : Finset (Fin K)), 0 ≤ padEntry W a b (i : ℕ) ((σ i : Fin K) : ℕ) := fun i _ =>
      padEntry_nonneg W a b hW (fun i => (ha i).le) (fun j => (hb j).le) _ _
    exact fun i => (sum_eq_zero_iff_of_nonneg hnn).mp hsum i (mem_univ i)
  -- no real row is sent to a phantom column, and no phantom row to a real column
  have hrow : ∀ i : Fin K, (i : ℕ) < m → ((σ i : Fin K) : ℕ) < n := by
    intro i hi
    by_contra hj
    have := hz i
    simp only [padEntry, hi, hj, dite_true, dite_false] at this
    exact (ha _).ne' this
  have hcol : ∀ i : Fin K, ((σ i : Fin K) : ℕ) < n → (i : ℕ) < m := by
    intro i hj
    by_contra hi
    have := hz i
    simp only [padEntry, hi, hj, dite_true, dite_false] at this
    exact (hb _).ne' this
  have hmn : m = n := by
    rcases lt_trichotomy m n with h | h | h
    · exfalso
      have hm : m < K := by omega
      have := hcol ⟨m, hm⟩ (by have := (σ ⟨m, hm⟩).isLt; omega)
      simp at this
    · exact h
    · exfalso
      have hn : n < K := by omega
      have := hrow (σ⁻¹ ⟨n, hn⟩) (by have := (σ⁻¹ ⟨n, hn⟩).isLt; omega)
      simp at this
  subst hmn
  have hK : K = m := Nat.max_self m
  refine ⟨(finCongr hK.symm).trans (σ.trans (finCongr hK)), fun i => ?_⟩
  have hi' := hrow (Fin.cast hK.symm i) (by simp)
  have := hz (Fin.cast hK.symm i)
  simp only [padEntry, Fin.coe_cast, i.isLt, hi', dite_true] at this
  exact this

/-- Max-type aggregator bound: if `Mf` is the least upper bound (with outside option `0`)
of `f`, and `Mg ≥ 0` bounds `g`, then `Mf ≤ Mg + paddedMin`. -/
lemma max_le_add_paddedMin (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ)
    (hW : ∀ i j, 0 ≤ W i j) (ha : ∀ i, 0 ≤ a i) (hb : ∀ j, 0 ≤ b j)
    (f : Fin m → ℝ) (g : Fin n → ℝ) (Mf Mg : ℝ)
    (h1 : ∀ i j, |f i - g j| ≤ W i j) (h2 : ∀ i, |f i| ≤ a i)
    (hMf : ∀ c, 0 ≤ c → (∀ i, f i ≤ c) → Mf ≤ c) (hMg0 : 0 ≤ Mg) (hMg : ∀ j, g j ≤ Mg) :
    Mf ≤ Mg + paddedMin W a b := by
  set K := max m n
  obtain ⟨σ, hσ⟩ := exists_opt W a b K
  have hD : paddedMin W a b = assignCost W a b K σ := hσ
  have hnn : ∀ x ∈ (univ : Finset (Fin K)), 0 ≤ padEntry W a b (x : ℕ) ((σ x : Fin K) : ℕ) := fun x _ =>
    padEntry_nonneg W a b hW ha hb _ _
  have hD0 : 0 ≤ assignCost W a b K σ := sum_nonneg hnn
  rw [hD]
  refine hMf _ (by linarith) fun i => ?_
  let i' : Fin K := ⟨i, lt_of_lt_of_le i.isLt (le_max_left _ _)⟩
  have hsingle : padEntry W a b i' (σ i') ≤ assignCost W a b K σ :=
    single_le_sum (f := fun x : Fin K => padEntry W a b (x : ℕ) ((σ x : Fin K) : ℕ)) hnn (mem_univ i')
  by_cases hj : ((σ i' : Fin K) : ℕ) < n
  · have e : padEntry W a b i' (σ i') = W i ⟨σ i', hj⟩ := by
      simp [padEntry, i', i.isLt, hj]
    rw [e] at hsingle
    have := h1 i ⟨σ i', hj⟩
    have := hMg ⟨σ i', hj⟩
    linarith [le_abs_self (f i - g ⟨σ i', hj⟩)]
  · have e : padEntry W a b i' (σ i') = a i := by
      simp [padEntry, i', i.isLt, hj]
    rw [e] at hsingle
    linarith [le_abs_self (f i), h2 i]

end

end RBM
