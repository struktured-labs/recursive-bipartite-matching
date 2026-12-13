import RBM.Hausdorff

/-!
# Recursive Wasserstein-1 at chance / Hausdorff at max (`rbmW`)

Probability-weighted decision trees `PTree` with zero phantom penalties:
* `chance` nodes carry explicit probabilities; two chance nodes are compared by the
  **exact Kantorovich / Wasserstein-1 optimal transport** `w1` of their child distributions;
* `maxN` nodes are compared by the **plain Hausdorff distance** of their (nonempty) child sets,
  with no outside option / no `leaf 0`;
* mixed pairs use Dirac / singleton lifting: a non-chance node is a point mass `[(1, t)]`
  against a chance node (`rbmW_eq_WL`), and a leaf is the singleton option set `[t]`
  against a decision node (`rbmW_eq_HL`).

Main results (all on `PTree.Valid` trees, **no alternation restriction**):
`rbmW_pseudometric`, `rbmW_val_lip`, `rbmW_abstraction_value_error`,
`rbmW_sure_val_collapse`, `rbmW_max_dup_zero`, `rbmW_chance_split_zero`,
`rbmW_boundprune_sound`, `depth3_separation_rbmW`.
-/

noncomputable section
open Finset

namespace RBM

/-! ## 1. Couplings and exact Wasserstein-1 -/

section W1
variable {m n l : ℕ}

/-- A probability vector. -/
def IsProb (p : Fin m → ℝ) : Prop := (∀ i, 0 ≤ p i) ∧ ∑ i, p i = 1

/-- A coupling (transport plan) of `p` and `q`. -/
def IsCoupling (p : Fin m → ℝ) (q : Fin n → ℝ) (π : Fin m → Fin n → ℝ) : Prop :=
  (∀ i j, 0 ≤ π i j) ∧ (∀ i, ∑ j, π i j = p i) ∧ (∀ j, ∑ i, π i j = q j)

/-- Transport cost of a plan. -/
def tcost (π C : Fin m → Fin n → ℝ) : ℝ := ∑ i, ∑ j, π i j * C i j

/-- **Exact Kantorovich / Wasserstein-1 optimal transport cost.** -/
def w1 (p : Fin m → ℝ) (q : Fin n → ℝ) (C : Fin m → Fin n → ℝ) : ℝ :=
  sInf {x | ∃ π, IsCoupling p q π ∧ tcost π C = x}

lemma tcost_nonneg {π C : Fin m → Fin n → ℝ} (hπ : ∀ i j, 0 ≤ π i j) (hC : ∀ i j, 0 ≤ C i j) :
    0 ≤ tcost π C :=
  sum_nonneg fun i _ => sum_nonneg fun j _ => mul_nonneg (hπ i j) (hC i j)

/-- The product coupling is valid. -/
theorem isCoupling_prod {p : Fin m → ℝ} {q : Fin n → ℝ} (hp : IsProb p) (hq : IsProb q) :
    IsCoupling p q (fun i j => p i * q j) := by
  refine ⟨fun i j => mul_nonneg (hp.1 i) (hq.1 j), fun i => ?_, fun j => ?_⟩
  · rw [← mul_sum, hq.2, mul_one]
  · rw [← sum_mul, hp.2, one_mul]

theorem coupling_nonempty {p : Fin m → ℝ} {q : Fin n → ℝ} (hp : IsProb p) (hq : IsProb q) :
    ∃ π, IsCoupling p q π := ⟨_, isCoupling_prod hp hq⟩

theorem w1_nonneg (p : Fin m → ℝ) (q : Fin n → ℝ) (C : Fin m → Fin n → ℝ)
    (hC : ∀ i j, 0 ≤ C i j) : 0 ≤ w1 p q C :=
  Real.sInf_nonneg (by rintro x ⟨π, hπ, rfl⟩; exact tcost_nonneg hπ.1 hC)

theorem w1_le {p : Fin m → ℝ} {q : Fin n → ℝ} {C π : Fin m → Fin n → ℝ} (hπ : IsCoupling p q π)
    (hC : ∀ i j, 0 ≤ C i j) : w1 p q C ≤ tcost π C :=
  csInf_le ⟨0, by rintro x ⟨π', hπ', rfl⟩; exact tcost_nonneg hπ'.1 hC⟩ ⟨π, hπ, rfl⟩

theorem le_w1 {p : Fin m → ℝ} {q : Fin n → ℝ} {C : Fin m → Fin n → ℝ} {x : ℝ}
    (hne : ∃ π, IsCoupling p q π) (h : ∀ π, IsCoupling p q π → x ≤ tcost π C) :
    x ≤ w1 p q C := by
  obtain ⟨π, hπ⟩ := hne
  exact le_csInf ⟨_, π, hπ, rfl⟩ (by rintro y ⟨π', hπ', rfl⟩; exact h π' hπ')

theorem w1_le_prod {p : Fin m → ℝ} {q : Fin n → ℝ} {C : Fin m → Fin n → ℝ} (hp : IsProb p)
    (hq : IsProb q) (hC : ∀ i j, 0 ≤ C i j) : w1 p q C ≤ ∑ i, ∑ j, p i * q j * C i j :=
  w1_le (isCoupling_prod hp hq) hC

/-- `w1_self`: the diagonal coupling has zero cost. -/
theorem w1_self (p : Fin m → ℝ) (C : Fin m → Fin m → ℝ) (hp : ∀ i, 0 ≤ p i)
    (hC : ∀ i j, 0 ≤ C i j) (h0 : ∀ i, C i i = 0) : w1 p p C = 0 := by
  have hπ : IsCoupling p p (fun i j => if i = j then p i else 0) := by
    refine ⟨fun i j => ?_, fun i => ?_, fun j => ?_⟩
    · dsimp only
      split_ifs
      · exact hp i
      · exact le_rfl
    · simp
    · simp
  refine le_antisymm ((w1_le hπ hC).trans_eq ?_) (w1_nonneg _ _ _ hC)
  simp [tcost, ite_mul, h0]

/-- `w1_symm`: transpose couplings. -/
theorem w1_symm (p : Fin m → ℝ) (q : Fin n → ℝ) (C : Fin m → Fin n → ℝ) :
    w1 q p (fun j i => C i j) = w1 p q C := by
  unfold w1
  congr 1
  ext x
  constructor
  · rintro ⟨π, ⟨h1, h2, h3⟩, rfl⟩
    exact ⟨fun i j => π j i, ⟨fun i j => h1 j i, h3, h2⟩, by simp only [tcost]; exact sum_comm⟩
  · rintro ⟨π, ⟨h1, h2, h3⟩, rfl⟩
    exact ⟨fun j i => π i j, ⟨fun j i => h1 i j, h3, h2⟩, by simp only [tcost]; exact sum_comm⟩

/-! ### Discrete gluing lemma -/

/-- Three-way glued plan `π₁ i j * π₂ j k / q j` (zero where `q j = 0`). -/
def glue3 (q : Fin n → ℝ) (π₁ : Fin m → Fin n → ℝ) (π₂ : Fin n → Fin l → ℝ)
    (i : Fin m) (j : Fin n) (k : Fin l) : ℝ :=
  if q j = 0 then 0 else π₁ i j * π₂ j k / q j

/-- Glued plan `π i k = ∑ j, if q j = 0 then 0 else π₁ i j * π₂ j k / q j`. -/
def glue (q : Fin n → ℝ) (π₁ : Fin m → Fin n → ℝ) (π₂ : Fin n → Fin l → ℝ)
    (i : Fin m) (k : Fin l) : ℝ :=
  ∑ j, glue3 q π₁ π₂ i j k

section Glue
variable {p : Fin m → ℝ} {q : Fin n → ℝ} {r : Fin l → ℝ} {π₁ : Fin m → Fin n → ℝ}
  {π₂ : Fin n → Fin l → ℝ}

lemma coupling_marg_nonneg (h₁ : IsCoupling p q π₁) (j : Fin n) : 0 ≤ q j := by
  rw [← h₁.2.2 j]; exact sum_nonneg fun i _ => h₁.1 i j

lemma coupling_left_zero (h₁ : IsCoupling p q π₁) {i : Fin m} {j : Fin n} (hq : q j = 0) :
    π₁ i j = 0 := by
  have : π₁ i j ≤ q j := by
    rw [← h₁.2.2 j]; exact single_le_sum (fun i' _ => h₁.1 i' j) (mem_univ i)
  linarith [h₁.1 i j]

lemma coupling_right_zero (h₂ : IsCoupling q r π₂) {j : Fin n} {k : Fin l} (hq : q j = 0) :
    π₂ j k = 0 := by
  have : π₂ j k ≤ q j := by
    rw [← h₂.2.1 j]; exact single_le_sum (fun k' _ => h₂.1 j k') (mem_univ k)
  linarith [h₂.1 j k]

lemma glue3_nonneg (h₁ : IsCoupling p q π₁) (h₂ : IsCoupling q r π₂) (i : Fin m) (j : Fin n)
    (k : Fin l) : 0 ≤ glue3 q π₁ π₂ i j k := by
  unfold glue3
  split_ifs
  · exact le_rfl
  · exact div_nonneg (mul_nonneg (h₁.1 i j) (h₂.1 j k)) (coupling_marg_nonneg h₁ j)

lemma glue3_sum_k (h₁ : IsCoupling p q π₁) (h₂ : IsCoupling q r π₂) (i : Fin m) (j : Fin n) :
    ∑ k, glue3 q π₁ π₂ i j k = π₁ i j := by
  unfold glue3
  by_cases hq : q j = 0
  · simp [hq, coupling_left_zero h₁ hq]
  · simp_rw [ite_eq_right hq]
    rw [← sum_div, ← mul_sum, h₂.2.1 j]
    field_simp

lemma glue3_sum_i (h₁ : IsCoupling p q π₁) (h₂ : IsCoupling q r π₂) (j : Fin n) (k : Fin l) :
    ∑ i, glue3 q π₁ π₂ i j k = π₂ j k := by
  unfold glue3
  by_cases hq : q j = 0
  · simp [hq, coupling_right_zero h₂ hq]
  · simp_rw [ite_eq_right hq]
    rw [← sum_div, ← sum_mul, h₁.2.2 j]
    field_simp

theorem glue_isCoupling (h₁ : IsCoupling p q π₁) (h₂ : IsCoupling q r π₂) :
    IsCoupling p r (glue q π₁ π₂) := by
  refine ⟨fun i k => sum_nonneg fun j _ => glue3_nonneg h₁ h₂ i j k, fun i => ?_, fun k => ?_⟩
  · simp only [glue]; rw [sum_comm]; simp only [glue3_sum_k h₁ h₂]; exact h₁.2.1 i
  · simp only [glue]; rw [sum_comm]; simp only [glue3_sum_i h₁ h₂]; exact h₂.2.2 k

theorem glue_cost (h₁ : IsCoupling p q π₁) (h₂ : IsCoupling q r π₂) (A : Fin m → Fin n → ℝ)
    (B : Fin n → Fin l → ℝ) (C : Fin m → Fin l → ℝ) (H : ∀ i j k, C i k ≤ A i j + B j k) :
    tcost (glue q π₁ π₂) C ≤ tcost π₁ A + tcost π₂ B := by
  have e1 : ∑ i, ∑ k, ∑ j, glue3 q π₁ π₂ i j k * A i j = tcost π₁ A := by
    unfold tcost
    refine sum_congr rfl fun i _ => ?_
    rw [sum_comm]
    refine sum_congr rfl fun j _ => ?_
    rw [← sum_mul, glue3_sum_k h₁ h₂]
  have e2 : ∑ i, ∑ k, ∑ j, glue3 q π₁ π₂ i j k * B j k = tcost π₂ B := by
    unfold tcost
    rw [sum_comm]
    have : ∀ k, ∑ i, ∑ j, glue3 q π₁ π₂ i j k * B j k = ∑ j, ∑ i, glue3 q π₁ π₂ i j k * B j k :=
      fun k => sum_comm
    rw [sum_congr rfl fun k _ => this k, sum_comm]
    refine sum_congr rfl fun j _ => sum_congr rfl fun k _ => ?_
    rw [← sum_mul, glue3_sum_i h₁ h₂]
  calc tcost (glue q π₁ π₂) C = ∑ i, ∑ k, ∑ j, glue3 q π₁ π₂ i j k * C i k := by
        unfold tcost glue; simp_rw [sum_mul]
    _ ≤ ∑ i, ∑ k, ∑ j, glue3 q π₁ π₂ i j k * (A i j + B j k) := by
        refine sum_le_sum fun i _ => sum_le_sum fun k _ => sum_le_sum fun j _ => ?_
        exact mul_le_mul_of_nonneg_left (H i j k) (glue3_nonneg h₁ h₂ i j k)
    _ = tcost π₁ A + tcost π₂ B := by
        simp_rw [mul_add, sum_add_distrib]; rw [e1, e2]

end Glue

/-- **Triangle inequality for `w1`** (via the discrete gluing lemma). -/
theorem w1_triangle {p : Fin m → ℝ} {q : Fin n → ℝ} {r : Fin l → ℝ} (hp : IsProb p)
    (hq : IsProb q) (hr : IsProb r) (A : Fin m → Fin n → ℝ) (B : Fin n → Fin l → ℝ)
    (C : Fin m → Fin l → ℝ) (hC : ∀ i k, 0 ≤ C i k) (H : ∀ i j k, C i k ≤ A i j + B j k) :
    w1 p r C ≤ w1 p q A + w1 q r B := by
  have key : ∀ π₁ π₂, IsCoupling p q π₁ → IsCoupling q r π₂ →
      w1 p r C ≤ tcost π₁ A + tcost π₂ B :=
    fun π₁ π₂ h₁ h₂ => (w1_le (glue_isCoupling h₁ h₂) hC).trans (glue_cost h₁ h₂ A B C H)
  have h1 : w1 p r C - w1 q r B ≤ w1 p q A := by
    refine le_w1 (coupling_nonempty hp hq) fun π₁ h₁ => ?_
    have : w1 p r C - tcost π₁ A ≤ w1 q r B :=
      le_w1 (coupling_nonempty hq hr) fun π₂ h₂ => by linarith [key π₁ π₂ h₁ h₂]
    linarith
  linarith

/-- **Expectations are 1-Lipschitz for `w1`.** -/
theorem w1_val_lip {p : Fin m → ℝ} {q : Fin n → ℝ} (hp : IsProb p) (hq : IsProb q)
    (f : Fin m → ℝ) (g : Fin n → ℝ) (C : Fin m → Fin n → ℝ) (H : ∀ i j, |f i - g j| ≤ C i j) :
    |∑ i, p i * f i - ∑ j, q j * g j| ≤ w1 p q C := by
  refine le_w1 (coupling_nonempty hp hq) fun π hπ => ?_
  have e : ∑ i, p i * f i - ∑ j, q j * g j = ∑ i, ∑ j, π i j * (f i - g j) := by
    simp_rw [mul_sub, sum_sub_distrib]
    congr 1
    · refine sum_congr rfl fun i _ => ?_
      rw [← sum_mul, hπ.2.1]
    · rw [sum_comm]
      refine sum_congr rfl fun j _ => ?_
      rw [← sum_mul, hπ.2.2]
  rw [e]
  refine (abs_sum_le_sum_abs _ _).trans (sum_le_sum fun i _ =>
    (abs_sum_le_sum_abs _ _).trans (sum_le_sum fun j _ => ?_))
  rw [abs_mul, abs_of_nonneg (hπ.1 i j)]
  exact mul_le_mul_of_nonneg_left (H i j) (hπ.1 i j)

/-- Point mass on the left (any one-point index type). -/
theorem w1_dirac_left_of {p : Fin m → ℝ} {q : Fin n → ℝ} (hm : ∀ i i' : Fin m, i = i')
    (i₀ : Fin m) (hp : ∀ i, p i = 1) (hq : IsProb q) (C : Fin m → Fin n → ℝ) :
    w1 p q C = ∑ j, q j * C i₀ j := by
  have : Subsingleton (Fin m) := ⟨hm⟩
  have hset : {x | ∃ π, IsCoupling p q π ∧ tcost π C = x} = {∑ j, q j * C i₀ j} := by
    ext x
    simp only [Set.mem_ofPred_eq, Set.mem_singleton_iff]
    constructor
    · rintro ⟨π, hπ, rfl⟩
      have hcol : ∀ j, π i₀ j = q j := fun j => by
        rw [← hπ.2.2 j, Fintype.sum_subsingleton _ i₀]
      simp only [tcost, Fintype.sum_subsingleton _ i₀, hcol]
    · rintro rfl
      refine ⟨fun _ j => q j, ⟨fun _ j => hq.1 j, fun i => by rw [hq.2, hp i], fun j => ?_⟩, ?_⟩
      · rw [Fintype.sum_subsingleton _ i₀]
      · simp only [tcost, Fintype.sum_subsingleton _ i₀]
  unfold w1
  rw [hset, csInf_singleton]

theorem w1_dirac_right_of {p : Fin m → ℝ} {q : Fin n → ℝ} (hn : ∀ j j' : Fin n, j = j')
    (j₀ : Fin n) (hq : ∀ j, q j = 1) (hp : IsProb p) (C : Fin m → Fin n → ℝ) :
    w1 p q C = ∑ i, p i * C i j₀ := by
  rw [← w1_symm]
  exact w1_dirac_left_of hn j₀ hq hp _

/-- `w1_dirac_left`: against a point mass, `w1 = ∑ j, q j * C 0 j`. -/
theorem w1_dirac_left (q : Fin n → ℝ) (hq : IsProb q) (C : Fin 1 → Fin n → ℝ) :
    w1 (fun _ => 1) q C = ∑ j, q j * C 0 j :=
  w1_dirac_left_of (fun i i' => Subsingleton.elim i i') 0 (fun _ => rfl) hq C

/-- `w1_dirac_right`: against a point mass, `w1 = ∑ i, p i * C i 0`. -/
theorem w1_dirac_right (p : Fin m → ℝ) (hp : IsProb p) (C : Fin m → Fin 1 → ℝ) :
    w1 p (fun _ => 1) C = ∑ i, p i * C i 0 :=
  w1_dirac_right_of (fun i i' => Subsingleton.elim i i') 0 (fun _ => rfl) hp C

/-- A merge map `f` (each target atom sent to one source atom) gives a coupling. -/
theorem w1_le_of_map {p : Fin m → ℝ} {q : Fin n → ℝ} (C : Fin m → Fin n → ℝ) (f : Fin n → Fin m)
    (hq : ∀ j, 0 ≤ q j) (hp : ∀ i, ∑ j, (if f j = i then q j else 0) = p i)
    (hC : ∀ i j, 0 ≤ C i j) : w1 p q C ≤ ∑ j, q j * C (f j) j := by
  have hπ : IsCoupling p q (fun i j => if f j = i then q j else 0) := by
    refine ⟨fun i j => ?_, hp, fun j => ?_⟩
    · dsimp only
      split_ifs
      · exact hq j
      · exact le_rfl
    · simp
  refine (w1_le hπ hC).trans_eq ?_
  unfold tcost
  rw [sum_comm]
  refine sum_congr rfl fun j _ => ?_
  simp [ite_mul]

end W1

/-! ## 2. Max and Hausdorff over finite nonempty index sets (no outside option) -/

section MaxHaus
variable {m n l : ℕ}

/-- Maximum over `Fin m` (0 by convention when `m = 0`; never used on valid trees). -/
def maxL (f : Fin m → ℝ) : ℝ :=
  if h : 0 < m then univ.sup' ⟨⟨0, h⟩, mem_univ _⟩ f else 0

lemma maxL_eq_sup' (f : Fin m → ℝ) [Nonempty (Fin m)] : maxL f = univ.sup' univ_nonempty f := by
  rw [maxL, dite_eq_left (Fin.pos_iff_nonempty.2 ‹_›)]

lemma le_maxL (f : Fin m → ℝ) (i : Fin m) : f i ≤ maxL f := by
  have : Nonempty (Fin m) := ⟨i⟩
  rw [maxL_eq_sup']; exact le_sup' f (mem_univ i)

lemma maxL_le (f : Fin m → ℝ) (hm : 0 < m) (C : ℝ) (h : ∀ i, f i ≤ C) : maxL f ≤ C := by
  have : Nonempty (Fin m) := Fin.pos_iff_nonempty.1 hm
  rw [maxL_eq_sup']; exact sup'_le _ _ fun i _ => h i

lemma exists_eq_maxL (f : Fin m → ℝ) (hm : 0 < m) : ∃ i, f i = maxL f := by
  have : Nonempty (Fin m) := Fin.pos_iff_nonempty.1 hm
  obtain ⟨i, -, hi⟩ := exists_mem_eq_sup' (univ_nonempty (α := Fin m)) f
  exact ⟨i, by rw [maxL_eq_sup', hi]⟩

lemma maxL_const_zero : maxL (fun _ : Fin m => (0 : ℝ)) = 0 := by
  unfold maxL
  split_ifs
  · exact sup'_const _ _
  · rfl

/-- **Hausdorff distance** `max (sup_i inf_j C i j) (sup_j inf_i C i j)` (0 if a side is empty). -/
def hausL (C : Fin m → Fin n → ℝ) : ℝ :=
  if h : 0 < m ∧ 0 < n then
    haveI : Nonempty (Fin m) := ⟨⟨0, h.1⟩⟩
    haveI : Nonempty (Fin n) := ⟨⟨0, h.2⟩⟩
    haus C
  else 0

lemma hausL_eq [Nonempty (Fin m)] [Nonempty (Fin n)] (C : Fin m → Fin n → ℝ) :
    hausL C = haus C := by
  rw [hausL, dite_eq_left ⟨Fin.pos_iff_nonempty.2 ‹_›, Fin.pos_iff_nonempty.2 ‹_›⟩]

theorem hausL_nonneg (C : Fin m → Fin n → ℝ) (hC : ∀ i j, 0 ≤ C i j) : 0 ≤ hausL C := by
  by_cases h : 0 < m ∧ 0 < n
  · have := Fin.pos_iff_nonempty.1 h.1
    have := Fin.pos_iff_nonempty.1 h.2
    rw [hausL_eq]; exact haus_nonneg C hC
  · rw [hausL, dite_eq_right h]

theorem hausL_comm (C : Fin m → Fin n → ℝ) : hausL (fun j i => C i j) = hausL C := by
  by_cases h : 0 < m ∧ 0 < n
  · have := Fin.pos_iff_nonempty.1 h.1
    have := Fin.pos_iff_nonempty.1 h.2
    rw [hausL_eq, hausL_eq]; exact haus_comm C
  · unfold hausL
    rw [dite_eq_right (fun h' => h ⟨h'.2, h'.1⟩), dite_eq_right h]

theorem hausL_self (C : Fin m → Fin m → ℝ) (h0 : ∀ i, C i i = 0) (hC : ∀ i j, 0 ≤ C i j) :
    hausL C = 0 := by
  by_cases h : 0 < m
  · have := Fin.pos_iff_nonempty.1 h
    rw [hausL_eq]; exact haus_self C h0 hC
  · unfold hausL
    rw [dite_eq_right (fun h' => h h'.1)]

theorem hausL_triangle (hm : 0 < m) (hn : 0 < n) (hl : 0 < l) (f : Fin m → Fin n → ℝ)
    (g : Fin n → Fin l → ℝ) (h : Fin m → Fin l → ℝ) (H : ∀ i j k, h i k ≤ f i j + g j k) :
    hausL h ≤ hausL f + hausL g := by
  have := Fin.pos_iff_nonempty.1 hm
  have := Fin.pos_iff_nonempty.1 hn
  have := Fin.pos_iff_nonempty.1 hl
  rw [hausL_eq, hausL_eq, hausL_eq]
  exact haus_triangle f g h H

/-- Maxima are 1-Lipschitz for the Hausdorff distance. -/
theorem abs_maxL_sub_le_hausL (hm : 0 < m) (hn : 0 < n) (x : Fin m → ℝ) (y : Fin n → ℝ)
    (C : Fin m → Fin n → ℝ) (H : ∀ i j, |x i - y j| ≤ C i j) :
    |maxL x - maxL y| ≤ hausL C := by
  have := Fin.pos_iff_nonempty.1 hm
  have := Fin.pos_iff_nonempty.1 hn
  rw [maxL_eq_sup', maxL_eq_sup', hausL_eq]
  exact abs_sup'_sub_le_haus x y C H

/-- Hausdorff distance from a singleton = max distance. -/
theorem hausL_of_subsingleton_left (hm : ∀ i i' : Fin m, i = i') (i₀ : Fin m) (hn : 0 < n)
    (C : Fin m → Fin n → ℝ) : hausL C = maxL (C i₀) := by
  have : Nonempty (Fin m) := ⟨i₀⟩
  have := Fin.pos_iff_nonempty.1 hn
  rw [hausL_eq]
  apply le_antisymm
  · unfold haus
    refine max_le (hdir_le _ _ fun i => ⟨⟨0, hn⟩, ?_⟩) (hdir_le _ _ fun j => ⟨i₀, le_maxL _ j⟩)
    rw [hm i i₀]; exact le_maxL _ _
  · refine maxL_le _ hn _ fun j => le_max_of_le_right (le_hdir _ j _ fun i => ?_)
    rw [hm i i₀]

theorem hausL_of_subsingleton_right (hm : 0 < m) (hn : ∀ j j' : Fin n, j = j') (j₀ : Fin n)
    (C : Fin m → Fin n → ℝ) : hausL C = maxL (fun i => C i j₀) := by
  rw [← hausL_comm]
  exact hausL_of_subsingleton_left hn j₀ hm _

end MaxHaus

/-! ## 3. List-level wrappers -/

section Lists
variable {α : Type*}

/-- Expectation over a weighted list. -/
def EL (f : α → ℝ) (xs : List (ℝ × α)) : ℝ := ∑ i : Fin xs.length, (xs.get i).1 * f (xs.get i).2

/-- `w1` between two weighted lists, ground cost `d`. -/
def WL (d : α → α → ℝ) (xs ys : List (ℝ × α)) : ℝ :=
  w1 (fun i : Fin xs.length => (xs.get i).1) (fun j : Fin ys.length => (ys.get j).1)
    (fun i j => d (xs.get i).2 (ys.get j).2)

/-- Max over a list. -/
def ML (f : α → ℝ) (xs : List α) : ℝ := maxL fun i : Fin xs.length => f (xs.get i)

/-- Hausdorff distance between two lists, ground cost `d`. -/
def HL (d : α → α → ℝ) (xs ys : List α) : ℝ :=
  hausL fun (i : Fin xs.length) (j : Fin ys.length) => d (xs.get i) (ys.get j)

/-- Weighted list that is a probability distribution. -/
def IsProbL (xs : List (ℝ × α)) : Prop := (∀ p ∈ xs, 0 ≤ p.1) ∧ (xs.map Prod.fst).sum = 1

lemma sum_get_eq_map {β : Type*} (xs : List β) (g : β → ℝ) :
    ∑ i : Fin xs.length, g (xs.get i) = (xs.map g).sum := by
  rw [← List.sum_ofFn]
  congr 1
  exact List.ofFn_getElem_eq_map _ _

lemma EL_eq_map (f : α → ℝ) (xs : List (ℝ × α)) : EL f xs = (xs.map fun z => z.1 * f z.2).sum := by
  unfold EL; exact sum_get_eq_map xs (fun z => z.1 * f z.2)

lemma isProb_of {xs : List (ℝ × α)} (h : IsProbL xs) :
    IsProb (fun i : Fin xs.length => (xs.get i).1) := by
  refine ⟨fun i => h.1 _ (List.get_mem xs i), ?_⟩
  show ∑ i : Fin xs.length, (xs.get i).1 = 1
  rw [sum_get_eq_map xs Prod.fst]; exact h.2

lemma isProbL_single (x : α) : IsProbL [((1 : ℝ), x)] :=
  ⟨fun p hp => by rw [List.mem_singleton.1 hp]; exact zero_le_one, by simp⟩

lemma len_one_eq {β : Type*} (b : β) : ∀ i i' : Fin [b].length, i = i' := fun i i' =>
  Fin.ext (by
    have h1 := i.2
    have h2 := i'.2
    simp only [List.length_singleton] at h1 h2
    omega)

lemma EL_singleton (f : α → ℝ) (w : ℝ) (x : α) : EL f [(w, x)] = w * f x := by
  have : Subsingleton (Fin [(w, x)].length) := ⟨len_one_eq _⟩
  unfold EL
  rw [Fintype.sum_subsingleton _ ⟨0, by simp⟩]
  rfl

lemma le_ML (f : α → ℝ) {xs : List α} {x : α} (hx : x ∈ xs) : f x ≤ ML f xs := by
  obtain ⟨i, rfl⟩ := List.mem_iff_get.1 hx
  exact le_maxL (fun i : Fin xs.length => f (xs.get i)) i

lemma ML_le (f : α → ℝ) {xs : List α} (hne : xs ≠ []) (C : ℝ) (h : ∀ x ∈ xs, f x ≤ C) :
    ML f xs ≤ C :=
  maxL_le _ (List.length_pos_of_ne_nil hne) C fun i => h _ (List.get_mem xs i)

lemma exists_ML (f : α → ℝ) {xs : List α} (hne : xs ≠ []) : ∃ x ∈ xs, f x = ML f xs := by
  obtain ⟨i, hi⟩ := exists_eq_maxL (fun i : Fin xs.length => f (xs.get i))
    (List.length_pos_of_ne_nil hne)
  exact ⟨_, List.get_mem xs i, hi⟩

lemma ML_singleton (f : α → ℝ) (x : α) : ML f [x] = f x :=
  le_antisymm (ML_le f (List.cons_ne_nil x []) _ fun y hy => by rw [List.mem_singleton.1 hy])
    (le_ML f (List.mem_singleton_self x))

lemma ML_pair (f : α → ℝ) (x y : α) : ML f [x, y] = max (f x) (f y) := by
  refine le_antisymm (ML_le f (List.cons_ne_nil _ _) _ fun z hz => ?_)
    (max_le (le_ML f (by simp)) (le_ML f (by simp)))
  simp only [List.mem_cons, List.not_mem_nil, or_false] at hz
  rcases hz with rfl | rfl
  · exact le_max_left _ _
  · exact le_max_right _ _

lemma HL_nonneg (d : α → α → ℝ) (xs ys : List α) (h : ∀ x ∈ xs, ∀ y ∈ ys, 0 ≤ d x y) :
    0 ≤ HL d xs ys :=
  hausL_nonneg _ fun i j => h _ (List.get_mem xs i) _ (List.get_mem ys j)

lemma HL_triangle (d : α → α → ℝ) {xs ys zs : List α} (hx : xs ≠ []) (hy : ys ≠ []) (hz : zs ≠ [])
    (H : ∀ x ∈ xs, ∀ y ∈ ys, ∀ z ∈ zs, d x z ≤ d x y + d y z) :
    HL d xs zs ≤ HL d xs ys + HL d ys zs :=
  hausL_triangle (List.length_pos_of_ne_nil hx) (List.length_pos_of_ne_nil hy)
    (List.length_pos_of_ne_nil hz) _ _ _ fun i j k =>
      H _ (List.get_mem xs i) _ (List.get_mem ys j) _ (List.get_mem zs k)

lemma abs_ML_sub_le_HL (f : α → ℝ) (d : α → α → ℝ) {xs ys : List α} (hx : xs ≠ []) (hy : ys ≠ [])
    (H : ∀ x ∈ xs, ∀ y ∈ ys, |f x - f y| ≤ d x y) : |ML f xs - ML f ys| ≤ HL d xs ys :=
  abs_maxL_sub_le_hausL (List.length_pos_of_ne_nil hx) (List.length_pos_of_ne_nil hy) _ _ _
    fun i j => H _ (List.get_mem xs i) _ (List.get_mem ys j)

lemma HL_singleton_left (d : α → α → ℝ) (x : α) {ys : List α} (hy : ys ≠ []) :
    HL d [x] ys = ML (d x) ys :=
  hausL_of_subsingleton_left (len_one_eq x) ⟨0, by simp⟩ (List.length_pos_of_ne_nil hy) _

lemma HL_singleton_right (d : α → α → ℝ) {xs : List α} (y : α) (hx : xs ≠ []) :
    HL d xs [y] = ML (fun x => d x y) xs :=
  hausL_of_subsingleton_right (List.length_pos_of_ne_nil hx) (len_one_eq y) ⟨0, by simp⟩ _

lemma HL_singleton_both (d : α → α → ℝ) (x y : α) : HL d [x] [y] = d x y := by
  rw [HL_singleton_left d x (List.cons_ne_nil y []), ML_singleton]

lemma HL_eq_zero_of_mem (d : α → α → ℝ) {xs ys : List α} (hx : xs ≠ []) (hy : ys ≠ [])
    (h1 : ∀ x ∈ xs, x ∈ ys) (h2 : ∀ y ∈ ys, y ∈ xs) (h0 : ∀ x ∈ xs, d x x = 0)
    (hnn : ∀ x ∈ xs, ∀ y ∈ ys, 0 ≤ d x y) : HL d xs ys = 0 := by
  have := Fin.pos_iff_nonempty.1 (List.length_pos_of_ne_nil hx)
  have := Fin.pos_iff_nonempty.1 (List.length_pos_of_ne_nil hy)
  unfold HL
  rw [hausL_eq]
  refine le_antisymm (max_le (hdir_le _ 0 fun i => ?_) (hdir_le _ 0 fun j => ?_))
    (haus_nonneg _ fun i j => hnn _ (List.get_mem xs i) _ (List.get_mem ys j))
  · obtain ⟨j, hj⟩ := List.mem_iff_get.1 (h1 _ (List.get_mem xs i))
    exact ⟨j, le_of_eq (by rw [hj, h0 _ (List.get_mem xs i)])⟩
  · obtain ⟨i, hi⟩ := List.mem_iff_get.1 (h2 _ (List.get_mem ys j))
    refine ⟨i, le_of_eq ?_⟩
    show d (xs.get i) (ys.get j) = 0
    rw [hi]; exact h0 _ (h2 _ (List.get_mem ys j))

lemma WL_nonneg (d : α → α → ℝ) (xs ys : List (ℝ × α)) (h : ∀ x ∈ xs, ∀ y ∈ ys, 0 ≤ d x.2 y.2) :
    0 ≤ WL d xs ys :=
  w1_nonneg _ _ _ fun i j => h _ (List.get_mem xs i) _ (List.get_mem ys j)

lemma WL_triangle (d : α → α → ℝ) {xs ys zs : List (ℝ × α)} (hx : IsProbL xs) (hy : IsProbL ys)
    (hz : IsProbL zs) (hnn : ∀ x ∈ xs, ∀ z ∈ zs, 0 ≤ d x.2 z.2)
    (H : ∀ x ∈ xs, ∀ y ∈ ys, ∀ z ∈ zs, d x.2 z.2 ≤ d x.2 y.2 + d y.2 z.2) :
    WL d xs zs ≤ WL d xs ys + WL d ys zs :=
  w1_triangle (isProb_of hx) (isProb_of hy) (isProb_of hz) _ _ _
    (fun i k => hnn _ (List.get_mem xs i) _ (List.get_mem zs k))
    fun i j k => H _ (List.get_mem xs i) _ (List.get_mem ys j) _ (List.get_mem zs k)

lemma abs_EL_sub_le_WL (f : α → ℝ) (d : α → α → ℝ) {xs ys : List (ℝ × α)} (hx : IsProbL xs)
    (hy : IsProbL ys) (H : ∀ x ∈ xs, ∀ y ∈ ys, |f x.2 - f y.2| ≤ d x.2 y.2) :
    |EL f xs - EL f ys| ≤ WL d xs ys :=
  w1_val_lip (isProb_of hx) (isProb_of hy) (fun i => f (xs.get i).2) (fun j => f (ys.get j).2) _
    fun i j => H _ (List.get_mem xs i) _ (List.get_mem ys j)

lemma WL_dirac_left (d : α → α → ℝ) (x : α) {ys : List (ℝ × α)} (hy : IsProbL ys) :
    WL d [(1, x)] ys = EL (d x) ys :=
  w1_dirac_left_of (len_one_eq _) ⟨0, by simp⟩
    (fun i => by rw [len_one_eq _ i ⟨0, by simp⟩]; rfl) (isProb_of hy) _

lemma WL_dirac_right (d : α → α → ℝ) {xs : List (ℝ × α)} (y : α) (hx : IsProbL xs) :
    WL d xs [(1, y)] = EL (fun x => d x y) xs :=
  w1_dirac_right_of (len_one_eq _) ⟨0, by simp⟩
    (fun i => by rw [len_one_eq _ i ⟨0, by simp⟩]; rfl) (isProb_of hx) _

lemma WL_dirac_both (d : α → α → ℝ) (x y : α) : WL d [(1, x)] [(1, y)] = d x y := by
  rw [WL_dirac_left d x (isProbL_single y), EL_singleton, one_mul]

end Lists

/-! ## 4. Probability-weighted decision trees -/

/-- Probability-weighted decision tree. -/
inductive PTree where
  | leaf (v : ℝ)
  | chance (cs : List (ℝ × PTree))
  | maxN (cs : List PTree)

lemma psize_mem_chance {cs : List (ℝ × PTree)} {x : ℝ × PTree} (h : x ∈ cs) :
    sizeOf x.2 < sizeOf (PTree.chance cs) := by
  have h1 := List.sizeOf_lt_of_mem h
  obtain ⟨a, b⟩ := x
  simp only [PTree.chance.sizeOf_spec, Prod.mk.sizeOf_spec] at h1 ⊢
  omega

lemma psize_mem_maxN {cs : List PTree} {c : PTree} (h : c ∈ cs) :
    sizeOf c < sizeOf (PTree.maxN cs) := by
  have := List.sizeOf_lt_of_mem h
  simp only [PTree.maxN.sizeOf_spec]
  omega

lemma psize_get_chance (cs : List (ℝ × PTree)) (i : Fin cs.length) :
    sizeOf (cs.get i).2 < sizeOf (PTree.chance cs) := psize_mem_chance (List.get_mem cs i)

lemma psize_get_maxN (cs : List PTree) (i : Fin cs.length) :
    sizeOf (cs.get i) < sizeOf (PTree.maxN cs) := psize_mem_maxN (List.get_mem cs i)

/-- Validity: chance weights form a probability vector, decision nodes are nonempty. -/
def PTree.Valid : PTree → Prop
  | .leaf _ => True
  | .chance cs => (∀ p ∈ cs, 0 ≤ p.1) ∧ (cs.map Prod.fst).sum = 1 ∧ ∀ p ∈ cs, PTree.Valid p.2
  | .maxN cs => cs ≠ [] ∧ ∀ c ∈ cs, PTree.Valid c
termination_by t => sizeOf t
decreasing_by
  all_goals first
    | (have := psize_mem_chance ‹_ ∈ _›; omega)
    | (have := psize_mem_maxN ‹_ ∈ _›; omega)

theorem valid_leaf (v : ℝ) : (PTree.leaf v).Valid := by
  rw [PTree.Valid]; trivial

theorem valid_chance_iff (cs : List (ℝ × PTree)) :
    (PTree.chance cs).Valid ↔ IsProbL cs ∧ ∀ p ∈ cs, p.2.Valid := by
  rw [PTree.Valid]
  exact ⟨fun ⟨a, b, c⟩ => ⟨⟨a, b⟩, c⟩, fun ⟨⟨a, b⟩, c⟩ => ⟨a, b, c⟩⟩

theorem valid_maxN_iff (cs : List PTree) :
    (PTree.maxN cs).Valid ↔ cs ≠ [] ∧ ∀ c ∈ cs, c.Valid := by
  rw [PTree.Valid]

/-- Bellman value. -/
def pval : PTree → ℝ
  | .leaf v => v
  | .chance cs => ∑ i : Fin cs.length, (cs.get i).1 * pval (cs.get i).2
  | .maxN cs => maxL fun i : Fin cs.length => pval (cs.get i)
termination_by t => sizeOf t
decreasing_by
  all_goals first
    | (have := psize_get_chance cs i; omega)
    | (have := psize_get_maxN cs i; omega)

theorem pval_leaf (v : ℝ) : pval (.leaf v) = v := by rw [pval]

theorem pval_chance' (cs : List (ℝ × PTree)) : pval (.chance cs) = EL pval cs := by
  rw [pval]; rfl

/-- The chance equation exactly as specified. -/
theorem pval_chance (cs : List (ℝ × PTree)) :
    pval (.chance cs) = (cs.map fun (p, t) => p * pval t).sum := by
  rw [pval_chance', EL_eq_map]

theorem pval_maxN' (cs : List PTree) : pval (.maxN cs) = ML pval cs := by
  rw [pval]; rfl

/-- The max equation: a `Finset.sup'` over the (nonempty) children. -/
theorem pval_maxN (cs : List PTree) (h : cs ≠ []) :
    pval (.maxN cs) = univ.sup' ⟨⟨0, List.length_pos_of_ne_nil h⟩, mem_univ _⟩
      (fun i : Fin cs.length => pval (cs.get i)) := by
  rw [pval_maxN']
  unfold ML maxL
  rw [dite_eq_left (List.length_pos_of_ne_nil h)]

/-! ## 5. The recursive Wasserstein–Hausdorff distance -/

/-- **`rbmW`**: Wasserstein-1 at chance, Hausdorff at max, Dirac/singleton lifting for mixed
pairs, no phantom penalties. -/
def rbmW : PTree → PTree → ℝ
  | .leaf v, .leaf w => |v - w|
  | .leaf v, .chance ds => ∑ j : Fin ds.length, (ds.get j).1 * rbmW (.leaf v) (ds.get j).2
  | .leaf v, .maxN ds => maxL fun j : Fin ds.length => rbmW (.leaf v) (ds.get j)
  | .chance cs, .leaf w => ∑ i : Fin cs.length, (cs.get i).1 * rbmW (cs.get i).2 (.leaf w)
  | .chance cs, .chance ds =>
      w1 (fun i : Fin cs.length => (cs.get i).1) (fun j : Fin ds.length => (ds.get j).1)
        (fun i j => rbmW (cs.get i).2 (ds.get j).2)
  | .chance cs, .maxN ds => ∑ i : Fin cs.length, (cs.get i).1 * rbmW (cs.get i).2 (.maxN ds)
  | .maxN cs, .leaf w => maxL fun i : Fin cs.length => rbmW (cs.get i) (.leaf w)
  | .maxN cs, .chance ds => ∑ j : Fin ds.length, (ds.get j).1 * rbmW (.maxN cs) (ds.get j).2
  | .maxN cs, .maxN ds =>
      hausL fun (i : Fin cs.length) (j : Fin ds.length) => rbmW (cs.get i) (ds.get j)
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  all_goals first
    | (have := psize_get_chance ds j; omega)
    | (have := psize_get_maxN ds j; omega)
    | (have := psize_get_chance cs i; omega)
    | (have := psize_get_maxN cs i; omega)
    | (have := psize_get_chance cs i; have := psize_get_chance ds j; omega)
    | (have := psize_get_maxN cs i; have := psize_get_maxN ds j; omega)

theorem rbmW_leaf_leaf (v w : ℝ) : rbmW (.leaf v) (.leaf w) = |v - w| := by rw [rbmW]
theorem rbmW_leaf_chance (v : ℝ) (ds : List (ℝ × PTree)) :
    rbmW (.leaf v) (.chance ds) = EL (rbmW (.leaf v)) ds := by rw [rbmW]; rfl
theorem rbmW_leaf_maxN (v : ℝ) (ds : List PTree) :
    rbmW (.leaf v) (.maxN ds) = ML (rbmW (.leaf v)) ds := by rw [rbmW]; rfl
theorem rbmW_chance_leaf (cs : List (ℝ × PTree)) (w : ℝ) :
    rbmW (.chance cs) (.leaf w) = EL (fun s => rbmW s (.leaf w)) cs := by rw [rbmW]; rfl
theorem rbmW_chance_chance (cs ds : List (ℝ × PTree)) :
    rbmW (.chance cs) (.chance ds) = WL rbmW cs ds := by rw [rbmW]; rfl
theorem rbmW_chance_maxN (cs : List (ℝ × PTree)) (ds : List PTree) :
    rbmW (.chance cs) (.maxN ds) = EL (fun s => rbmW s (.maxN ds)) cs := by rw [rbmW]; rfl
theorem rbmW_maxN_leaf (cs : List PTree) (w : ℝ) :
    rbmW (.maxN cs) (.leaf w) = ML (fun c => rbmW c (.leaf w)) cs := by rw [rbmW]; rfl
theorem rbmW_maxN_chance (cs : List PTree) (ds : List (ℝ × PTree)) :
    rbmW (.maxN cs) (.chance ds) = EL (rbmW (.maxN cs)) ds := by rw [rbmW]; rfl
theorem rbmW_maxN_maxN (cs ds : List PTree) :
    rbmW (.maxN cs) (.maxN ds) = HL rbmW cs ds := by rw [rbmW]; rfl

/-! ### Kinds and liftings -/

def PTree.IsChance : PTree → Prop
  | .chance _ => True
  | _ => False

def PTree.IsMax : PTree → Prop
  | .maxN _ => True
  | _ => False

/-- Dirac lifting: a chance node is its distribution, anything else a point mass. -/
def lift : PTree → List (ℝ × PTree)
  | .chance cs => cs
  | t => [(1, t)]

/-- Singleton lifting: a decision node is its option set, anything else a singleton. -/
def opts : PTree → List PTree
  | .maxN cs => cs
  | t => [t]

lemma eq_leaf_of {t : PTree} (h1 : ¬ t.IsChance) (h2 : ¬ t.IsMax) : ∃ v, t = .leaf v := by
  cases t with
  | leaf v => exact ⟨v, rfl⟩
  | chance cs => exact (h1 trivial).elim
  | maxN cs => exact (h2 trivial).elim

lemma valid_lift {t : PTree} (ht : t.Valid) : IsProbL (lift t) ∧ ∀ x ∈ lift t, x.2.Valid := by
  cases t with
  | chance cs => exact (valid_chance_iff cs).1 ht
  | leaf v => exact ⟨isProbL_single _, fun x hx => by rw [List.mem_singleton.1 hx]; exact ht⟩
  | maxN cs => exact ⟨isProbL_single _, fun x hx => by rw [List.mem_singleton.1 hx]; exact ht⟩

lemma valid_opts {t : PTree} (ht : t.Valid) (hc : ¬ t.IsChance) :
    opts t ≠ [] ∧ ∀ y ∈ opts t, y.Valid := by
  cases t with
  | leaf v => exact ⟨List.cons_ne_nil _ _, fun y hy => by rw [List.mem_singleton.1 hy]; exact ht⟩
  | chance cs => exact (hc trivial).elim
  | maxN cs => exact (valid_maxN_iff cs).1 ht

lemma lift_size {t : PTree} {x : ℝ × PTree} (hx : x ∈ lift t) :
    sizeOf x.2 ≤ sizeOf t ∧ (t.IsChance → sizeOf x.2 < sizeOf t) := by
  cases t with
  | chance cs => exact ⟨(psize_mem_chance hx).le, fun _ => psize_mem_chance hx⟩
  | leaf v =>
      have : x = (1, .leaf v) := List.mem_singleton.1 hx
      subst this; exact ⟨le_rfl, fun h => (h : False).elim⟩
  | maxN cs =>
      have : x = (1, .maxN cs) := List.mem_singleton.1 hx
      subst this; exact ⟨le_rfl, fun h => (h : False).elim⟩

lemma opts_size {t y : PTree} (hy : y ∈ opts t) :
    sizeOf y ≤ sizeOf t ∧ (t.IsMax → sizeOf y < sizeOf t) := by
  cases t with
  | maxN cs => exact ⟨(psize_mem_maxN hy).le, fun _ => psize_mem_maxN hy⟩
  | leaf v =>
      have : y = .leaf v := List.mem_singleton.1 hy
      subst this; exact ⟨le_rfl, fun h => (h : False).elim⟩
  | chance cs =>
      have : y = .chance cs := List.mem_singleton.1 hy
      subst this; exact ⟨le_rfl, fun h => (h : False).elim⟩

/-- **Dirac lifting**: every `rbmW` value is a `w1` between the lifted distributions. -/
theorem rbmW_eq_WL (a b : PTree) (ha : a.Valid) (hb : b.Valid) :
    rbmW a b = WL rbmW (lift a) (lift b) := by
  have pa := (valid_lift ha).1
  have pb := (valid_lift hb).1
  cases a with
  | leaf v =>
    cases b with
    | leaf w => exact (WL_dirac_both _ _ _).symm
    | chance ds => rw [rbmW_leaf_chance]; exact (WL_dirac_left _ _ pb).symm
    | maxN ds => exact (WL_dirac_both _ _ _).symm
  | chance cs =>
    cases b with
    | leaf w => rw [rbmW_chance_leaf]; exact (WL_dirac_right _ _ pa).symm
    | chance ds => exact rbmW_chance_chance cs ds
    | maxN ds => rw [rbmW_chance_maxN]; exact (WL_dirac_right _ _ pa).symm
  | maxN cs =>
    cases b with
    | leaf w => exact (WL_dirac_both _ _ _).symm
    | chance ds => rw [rbmW_maxN_chance]; exact (WL_dirac_left _ _ pb).symm
    | maxN ds => exact (WL_dirac_both _ _ _).symm

/-- **Singleton lifting**: between non-chance nodes, `rbmW` is a Hausdorff distance of option sets. -/
theorem rbmW_eq_HL (a b : PTree) (hac : ¬ a.IsChance) (hbc : ¬ b.IsChance) (ha : a.Valid)
    (hb : b.Valid) : rbmW a b = HL rbmW (opts a) (opts b) := by
  have na := (valid_opts ha hac).1
  have nb := (valid_opts hb hbc).1
  cases a with
  | chance cs => exact (hac trivial).elim
  | leaf v =>
    cases b with
    | chance ds => exact (hbc trivial).elim
    | leaf w => exact (HL_singleton_both _ _ _).symm
    | maxN ds =>
        show _ = HL rbmW [PTree.leaf v] ds
        rw [rbmW_leaf_maxN, HL_singleton_left _ _ (show ds ≠ [] from nb)]
  | maxN cs =>
    cases b with
    | chance ds => exact (hbc trivial).elim
    | leaf w =>
        show _ = HL rbmW cs [PTree.leaf w]
        rw [rbmW_maxN_leaf, HL_singleton_right _ _ (show cs ≠ [] from na)]
    | maxN ds => exact rbmW_maxN_maxN cs ds

theorem pval_eq_EL (t : PTree) : pval t = EL pval (lift t) := by
  cases t with
  | chance cs => exact pval_chance' cs
  | leaf v => exact ((EL_singleton _ _ _).trans (one_mul _)).symm
  | maxN cs => exact ((EL_singleton _ _ _).trans (one_mul _)).symm

theorem pval_eq_ML (t : PTree) (hc : ¬ t.IsChance) : pval t = ML pval (opts t) := by
  cases t with
  | chance cs => exact (hc trivial).elim
  | leaf v => exact (ML_singleton _ _).symm
  | maxN cs => exact pval_maxN' cs

/-! ### Pseudometric -/

theorem rbmW_nonneg_aux (N : ℕ) : ∀ a b : PTree, sizeOf a + sizeOf b ≤ N → a.Valid → b.Valid →
    0 ≤ rbmW a b := by
  induction N using Nat.strong_induction_on with
  | _ N ih =>
  intro a b hN ha hb
  by_cases hch : a.IsChance ∨ b.IsChance
  · rw [rbmW_eq_WL a b ha hb]
    refine WL_nonneg _ _ _ fun x hx y hy => ih _ ?_ x.2 y.2 le_rfl
      ((valid_lift ha).2 x hx) ((valid_lift hb).2 y hy)
    have s1 := (lift_size hx).1
    have s2 := (lift_size hy).1
    rcases hch with h | h
    · have := (lift_size hx).2 h; omega
    · have := (lift_size hy).2 h; omega
  · obtain ⟨hac, hbc⟩ := not_or.1 hch
    by_cases hm : a.IsMax ∨ b.IsMax
    · rw [rbmW_eq_HL a b hac hbc ha hb]
      refine HL_nonneg _ _ _ fun x hx y hy => ih _ ?_ x y le_rfl
        ((valid_opts ha hac).2 x hx) ((valid_opts hb hbc).2 y hy)
      have s1 := (opts_size hx).1
      have s2 := (opts_size hy).1
      rcases hm with h | h
      · have := (opts_size hx).2 h; omega
      · have := (opts_size hy).2 h; omega
    · obtain ⟨hma, hmb⟩ := not_or.1 hm
      obtain ⟨v, rfl⟩ := eq_leaf_of hac hma
      obtain ⟨w, rfl⟩ := eq_leaf_of hbc hmb
      rw [rbmW_leaf_leaf]; exact abs_nonneg _

theorem rbmW_nonneg (a b : PTree) (ha : a.Valid) (hb : b.Valid) : 0 ≤ rbmW a b :=
  rbmW_nonneg_aux _ a b le_rfl ha hb

theorem rbmW_self : ∀ t : PTree, t.Valid → rbmW t t = 0
  | .leaf v, _ => by rw [rbmW_leaf_leaf]; simp
  | .chance cs, h => by
      have hv := (valid_chance_iff cs).1 h
      rw [rbmW_chance_chance]
      unfold WL
      exact w1_self _ _ (fun i => hv.1.1 _ (List.get_mem cs i))
        (fun i j => rbmW_nonneg _ _ (hv.2 _ (List.get_mem cs i)) (hv.2 _ (List.get_mem cs j)))
        (fun i => rbmW_self (cs.get i).2 (hv.2 _ (List.get_mem cs i)))
  | .maxN cs, h => by
      have hv := (valid_maxN_iff cs).1 h
      rw [rbmW_maxN_maxN]
      unfold HL
      exact hausL_self _ (fun i => rbmW_self (cs.get i) (hv.2 _ (List.get_mem cs i)))
        (fun i j => rbmW_nonneg _ _ (hv.2 _ (List.get_mem cs i)) (hv.2 _ (List.get_mem cs j)))
termination_by t _ => sizeOf t
decreasing_by
  all_goals first
    | (have := psize_get_chance cs i; omega)
    | (have := psize_get_maxN cs i; omega)

/-- Symmetry holds for **all** trees (no validity needed). -/
theorem rbmW_symm : ∀ a b : PTree, rbmW a b = rbmW b a
  | .leaf v, .leaf w => by rw [rbmW_leaf_leaf, rbmW_leaf_leaf, abs_sub_comm]
  | .leaf v, .chance ds => by
      rw [rbmW_leaf_chance, rbmW_chance_leaf]
      unfold EL
      exact sum_congr rfl fun j _ => by dsimp only; rw [rbmW_symm (.leaf v) (ds.get j).2]
  | .leaf v, .maxN ds => by
      rw [rbmW_leaf_maxN, rbmW_maxN_leaf]
      unfold ML
      congr 1
      funext j
      exact rbmW_symm (.leaf v) (ds.get j)
  | .chance cs, .leaf w => by
      rw [rbmW_leaf_chance, rbmW_chance_leaf]
      unfold EL
      exact sum_congr rfl fun i _ => by dsimp only; rw [rbmW_symm (cs.get i).2 (.leaf w)]
  | .chance cs, .chance ds => by
      rw [rbmW_chance_chance, rbmW_chance_chance]
      unfold WL
      rw [← w1_symm (fun i : Fin cs.length => (cs.get i).1) (fun j : Fin ds.length => (ds.get j).1)]
      congr 1
      funext j i
      exact rbmW_symm (cs.get i).2 (ds.get j).2
  | .chance cs, .maxN ds => by
      rw [rbmW_chance_maxN, rbmW_maxN_chance]
      unfold EL
      exact sum_congr rfl fun i _ => by dsimp only; rw [rbmW_symm (cs.get i).2 (.maxN ds)]
  | .maxN cs, .leaf w => by
      rw [rbmW_leaf_maxN, rbmW_maxN_leaf]
      unfold ML
      congr 1
      funext i
      exact rbmW_symm (cs.get i) (.leaf w)
  | .maxN cs, .chance ds => by
      rw [rbmW_chance_maxN, rbmW_maxN_chance]
      unfold EL
      exact sum_congr rfl fun j _ => by dsimp only; rw [rbmW_symm (.maxN cs) (ds.get j).2]
  | .maxN cs, .maxN ds => by
      rw [rbmW_maxN_maxN, rbmW_maxN_maxN]
      unfold HL
      rw [← hausL_comm (fun (i : Fin cs.length) (j : Fin ds.length) => rbmW (cs.get i) (ds.get j))]
      congr 1
      funext j i
      exact rbmW_symm (cs.get i) (ds.get j)
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  all_goals first
    | (have := psize_get_chance ds j; omega)
    | (have := psize_get_maxN ds j; omega)
    | (have := psize_get_chance cs i; omega)
    | (have := psize_get_maxN cs i; omega)
    | (have := psize_get_chance cs i; have := psize_get_chance ds j; omega)
    | (have := psize_get_maxN cs i; have := psize_get_maxN ds j; omega)

theorem rbmW_triangle_aux (N : ℕ) : ∀ a b c : PTree, sizeOf a + sizeOf b + sizeOf c ≤ N →
    a.Valid → b.Valid → c.Valid → rbmW a c ≤ rbmW a b + rbmW b c := by
  induction N using Nat.strong_induction_on with
  | _ N ih =>
  intro a b c hN ha hb hc
  by_cases hch : a.IsChance ∨ b.IsChance ∨ c.IsChance
  · rw [rbmW_eq_WL a c ha hc, rbmW_eq_WL a b ha hb, rbmW_eq_WL b c hb hc]
    refine WL_triangle _ (valid_lift ha).1 (valid_lift hb).1 (valid_lift hc).1
      (fun x hx z hz => rbmW_nonneg _ _ ((valid_lift ha).2 x hx) ((valid_lift hc).2 z hz))
      fun x hx y hy z hz => ih _ ?_ x.2 y.2 z.2 le_rfl ((valid_lift ha).2 x hx)
        ((valid_lift hb).2 y hy) ((valid_lift hc).2 z hz)
    have s1 := (lift_size hx).1
    have s2 := (lift_size hy).1
    have s3 := (lift_size hz).1
    rcases hch with h | h | h
    · have := (lift_size hx).2 h; omega
    · have := (lift_size hy).2 h; omega
    · have := (lift_size hz).2 h; omega
  · obtain ⟨hac, hbc, hcc⟩ : ¬ a.IsChance ∧ ¬ b.IsChance ∧ ¬ c.IsChance := by tauto
    by_cases hm : a.IsMax ∨ b.IsMax ∨ c.IsMax
    · rw [rbmW_eq_HL a c hac hcc ha hc, rbmW_eq_HL a b hac hbc ha hb,
        rbmW_eq_HL b c hbc hcc hb hc]
      refine HL_triangle _ (valid_opts ha hac).1 (valid_opts hb hbc).1 (valid_opts hc hcc).1
        fun x hx y hy z hz => ih _ ?_ x y z le_rfl ((valid_opts ha hac).2 x hx)
          ((valid_opts hb hbc).2 y hy) ((valid_opts hc hcc).2 z hz)
      have s1 := (opts_size hx).1
      have s2 := (opts_size hy).1
      have s3 := (opts_size hz).1
      rcases hm with h | h | h
      · have := (opts_size hx).2 h; omega
      · have := (opts_size hy).2 h; omega
      · have := (opts_size hz).2 h; omega
    · obtain ⟨hma, hmb, hmc⟩ : ¬ a.IsMax ∧ ¬ b.IsMax ∧ ¬ c.IsMax := by tauto
      obtain ⟨u, rfl⟩ := eq_leaf_of hac hma
      obtain ⟨v, rfl⟩ := eq_leaf_of hbc hmb
      obtain ⟨w, rfl⟩ := eq_leaf_of hcc hmc
      rw [rbmW_leaf_leaf, rbmW_leaf_leaf, rbmW_leaf_leaf]
      exact abs_sub_le u v w

/-- **Unconditional triangle inequality** on valid trees: every mix of leaf / chance / max
nodes, with no alternation restriction. -/
theorem rbmW_triangle (a b c : PTree) (ha : a.Valid) (hb : b.Valid) (hc : c.Valid) :
    rbmW a c ≤ rbmW a b + rbmW b c :=
  rbmW_triangle_aux _ a b c le_rfl ha hb hc

/-- **`rbmW` is a pseudometric on valid `PTree`s.** -/
theorem rbmW_pseudometric :
    (∀ a b : PTree, a.Valid → b.Valid → 0 ≤ rbmW a b) ∧
    (∀ a : PTree, a.Valid → rbmW a a = 0) ∧
    (∀ a b : PTree, rbmW a b = rbmW b a) ∧
    (∀ a b c : PTree, a.Valid → b.Valid → c.Valid → rbmW a c ≤ rbmW a b + rbmW b c) :=
  ⟨rbmW_nonneg, rbmW_self, rbmW_symm, rbmW_triangle⟩

/-! ### Value bound -/

theorem rbmW_val_lip_aux (N : ℕ) : ∀ a b : PTree, sizeOf a + sizeOf b ≤ N → a.Valid → b.Valid →
    |pval a - pval b| ≤ rbmW a b := by
  induction N using Nat.strong_induction_on with
  | _ N ih =>
  intro a b hN ha hb
  by_cases hch : a.IsChance ∨ b.IsChance
  · rw [pval_eq_EL a, pval_eq_EL b, rbmW_eq_WL a b ha hb]
    refine abs_EL_sub_le_WL _ _ (valid_lift ha).1 (valid_lift hb).1 fun x hx y hy =>
      ih _ ?_ x.2 y.2 le_rfl ((valid_lift ha).2 x hx) ((valid_lift hb).2 y hy)
    have s1 := (lift_size hx).1
    have s2 := (lift_size hy).1
    rcases hch with h | h
    · have := (lift_size hx).2 h; omega
    · have := (lift_size hy).2 h; omega
  · obtain ⟨hac, hbc⟩ := not_or.1 hch
    by_cases hm : a.IsMax ∨ b.IsMax
    · rw [pval_eq_ML a hac, pval_eq_ML b hbc, rbmW_eq_HL a b hac hbc ha hb]
      refine abs_ML_sub_le_HL _ _ (valid_opts ha hac).1 (valid_opts hb hbc).1 fun x hx y hy =>
        ih _ ?_ x y le_rfl ((valid_opts ha hac).2 x hx) ((valid_opts hb hbc).2 y hy)
      have s1 := (opts_size hx).1
      have s2 := (opts_size hy).1
      rcases hm with h | h
      · have := (opts_size hx).2 h; omega
      · have := (opts_size hy).2 h; omega
    · obtain ⟨hma, hmb⟩ := not_or.1 hm
      obtain ⟨v, rfl⟩ := eq_leaf_of hac hma
      obtain ⟨w, rfl⟩ := eq_leaf_of hbc hmb
      rw [rbmW_leaf_leaf, pval_leaf, pval_leaf]

/-- **Bellman values are 1-Lipschitz for `rbmW`.** -/
theorem rbmW_val_lip (a b : PTree) (ha : a.Valid) (hb : b.Valid) :
    |pval a - pval b| ≤ rbmW a b :=
  rbmW_val_lip_aux _ a b le_rfl ha hb

/-- **Abstraction value error**: an `ε`-cover in `rbmW` loses at most `ε` of value. -/
theorem rbmW_abstraction_value_error (S reps : Set PTree) (ε : ℝ) (hS : ∀ T ∈ S, T.Valid)
    (hR : ∀ R ∈ reps, R.Valid) (h : ∀ T ∈ S, ∃ R ∈ reps, rbmW T R ≤ ε) :
    ∀ T ∈ S, ∃ R ∈ reps, |pval T - pval R| ≤ ε := fun T hT => by
  obtain ⟨R, hR', hd⟩ := h T hT
  exact ⟨R, hR', (rbmW_val_lip T R (hS T hT) (hR R hR')).trans hd⟩

/-! ### Zero-distance invariances -/

/-- Every leaf of the tree carries payoff `v`. -/
def AllLeaves (v : ℝ) : PTree → Prop
  | .leaf w => w = v
  | .chance cs => ∀ p ∈ cs, AllLeaves v p.2
  | .maxN cs => ∀ c ∈ cs, AllLeaves v c
termination_by t => sizeOf t
decreasing_by
  all_goals first
    | (have := psize_mem_chance ‹_ ∈ _›; omega)
    | (have := psize_mem_maxN ‹_ ∈ _›; omega)

/-- **Sure-value collapse**: a valid tree all of whose leaves are `v` is at distance 0 from
`leaf v` (e.g. any sure-win tree is at distance 0 from `Leaf 1`). -/
theorem rbmW_sure_val_collapse : ∀ (T : PTree) (v : ℝ), T.Valid → AllLeaves v T →
    rbmW T (.leaf v) = 0
  | .leaf w, v, _, h => by
      rw [AllLeaves] at h
      rw [rbmW_leaf_leaf, h, sub_self, abs_zero]
  | .chance cs, v, hv, h => by
      rw [AllLeaves] at h
      have hv' := (valid_chance_iff cs).1 hv
      rw [rbmW_chance_leaf]
      unfold EL
      exact sum_eq_zero fun i _ => by
        dsimp only
        rw [rbmW_sure_val_collapse (cs.get i).2 v (hv'.2 _ (List.get_mem cs i))
          (h _ (List.get_mem cs i)), mul_zero]
  | .maxN cs, v, hv, h => by
      rw [AllLeaves] at h
      have hv' := (valid_maxN_iff cs).1 hv
      rw [rbmW_maxN_leaf]
      unfold ML
      have : (fun i : Fin cs.length => rbmW (cs.get i) (.leaf v)) = fun _ => 0 :=
        funext fun i => rbmW_sure_val_collapse (cs.get i) v (hv'.2 _ (List.get_mem cs i))
          (h _ (List.get_mem cs i))
      show maxL (fun i : Fin cs.length => rbmW (cs.get i) (.leaf v)) = 0
      rw [this, maxL_const_zero]
termination_by T _ _ _ => sizeOf T
decreasing_by
  all_goals first
    | (have := psize_get_chance cs i; omega)
    | (have := psize_get_maxN cs i; omega)

/-- Consequently the value of such a tree is exactly `v`. -/
theorem pval_of_allLeaves (T : PTree) (v : ℝ) (hT : T.Valid) (h : AllLeaves v T) : pval T = v := by
  have := rbmW_val_lip T (.leaf v) hT (valid_leaf v)
  rw [rbmW_sure_val_collapse T v hT h, pval_leaf] at this
  linarith [abs_nonneg (pval T - v), abs_sub_abs_le_abs_sub (pval T - v) 0,
    abs_eq_zero.1 (le_antisymm this (abs_nonneg _))]

/-- Decision nodes are compared as **sets** of options. -/
theorem rbmW_maxN_eq_zero_of_mem (cs ds : List PTree) (hc : (PTree.maxN cs).Valid)
    (hd : (PTree.maxN ds).Valid) (h1 : ∀ c ∈ cs, c ∈ ds) (h2 : ∀ d ∈ ds, d ∈ cs) :
    rbmW (.maxN cs) (.maxN ds) = 0 := by
  have hc' := (valid_maxN_iff cs).1 hc
  have hd' := (valid_maxN_iff ds).1 hd
  rw [rbmW_maxN_maxN]
  exact HL_eq_zero_of_mem _ hc'.1 hd'.1 h1 h2 (fun x hx => rbmW_self x (hc'.2 x hx))
    fun x hx y hy => rbmW_nonneg x y (hc'.2 x hx) (hd'.2 y hy)

/-- **Duplicating an action costs nothing.** -/
theorem rbmW_max_dup_zero (c : PTree) (cs : List PTree) (h : (PTree.maxN (c :: cs)).Valid) :
    rbmW (.maxN (c :: cs)) (.maxN (c :: c :: cs)) = 0 := by
  have h' := (valid_maxN_iff _).1 h
  refine rbmW_maxN_eq_zero_of_mem _ _ h ((valid_maxN_iff _).2 ⟨List.cons_ne_nil _ _, ?_⟩) ?_ ?_
  · intro x hx
    refine h'.2 x ?_
    simp only [List.mem_cons] at hx ⊢
    tauto
  · intro x hx
    exact List.mem_cons_of_mem _ hx
  · intro x hx
    simp only [List.mem_cons] at hx ⊢
    tauto

/-- **Splitting a chance branch costs nothing**: `(p + q, T)` vs `(p, T), (q, T)`. -/
theorem rbmW_chance_split_zero (p q : ℝ) (T : PTree) (rest : List (ℝ × PTree)) (hp : 0 ≤ p)
    (hq : 0 ≤ q) (h : (PTree.chance ((p + q, T) :: rest)).Valid) :
    rbmW (.chance ((p + q, T) :: rest)) (.chance ((p, T) :: (q, T) :: rest)) = 0 := by
  obtain ⟨⟨hw, hs⟩, hv⟩ := (valid_chance_iff _).1 h
  have hT : T.Valid := hv (p + q, T) (List.mem_cons.2 (Or.inl rfl))
  have h2 : (PTree.chance ((p, T) :: (q, T) :: rest)).Valid := by
    refine (valid_chance_iff _).2 ⟨⟨?_, ?_⟩, ?_⟩
    · intro x hx
      simp only [List.mem_cons] at hx
      rcases hx with rfl | rfl | hx
      · exact hp
      · exact hq
      · exact hw x (List.mem_cons_of_mem _ hx)
    · simp only [List.map_cons, List.sum_cons] at hs ⊢
      linarith
    · intro x hx
      simp only [List.mem_cons] at hx
      rcases hx with rfl | rfl | hx
      · exact hT
      · exact hT
      · exact hv x (List.mem_cons_of_mem _ hx)
  obtain ⟨⟨hw2, -⟩, hv2⟩ := (valid_chance_iff _).1 h2
  rw [rbmW_chance_chance]
  refine le_antisymm ?_ (WL_nonneg _ _ _ fun x hx y hy => rbmW_nonneg _ _ (hv x hx) (hv2 y hy))
  unfold WL
  let f : Fin ((p, T) :: (q, T) :: rest).length → Fin ((p + q, T) :: rest).length :=
    fun j => Fin.cases 0 (fun j' => Fin.cases 0 Fin.succ j') j
  refine (w1_le_of_map _ f (fun j => hw2 _ (List.get_mem _ j)) ?_
    (fun i j => rbmW_nonneg _ _ (hv _ (List.get_mem _ i)) (hv2 _ (List.get_mem _ j)))).trans_eq ?_
  · intro i
    rcases i with ⟨_ | k, hk⟩
    · simp [f, Fin.sum_univ_succ]
    · have hk' : k < rest.length := by simpa using hk
      simp [f, Fin.sum_univ_succ, Fin.ext_iff]
      rw [Finset.sum_eq_single ⟨k, hk'⟩]
      · simp
      · intro b _ hb
        exact ite_eq_right (fun h => hb (Fin.ext h))
      · intro h
        exact absurd (mem_univ _) h
  · refine sum_eq_zero fun j _ => ?_
    rcases j with ⟨_ | _ | k, hk⟩
    · show p * rbmW T T = 0
      rw [rbmW_self T hT, mul_zero]
    · show q * rbmW T T = 0
      rw [rbmW_self T hT, mul_zero]
    · have hk' : k < rest.length := by simpa using hk
      have := rbmW_self (rest.get ⟨k, hk'⟩).2 (hv _ (List.mem_cons_of_mem _ (List.get_mem _ _)))
      simp_all [f]

/-! ### Solve-free bound pruning -/

open Classical in
/-- **Bound-only pruning is sound**: with sound bounds `lb ≤ pval ≤ ub` on the children of a
decision node, deleting every child `c` with `ub c < lb c'` for some sibling `c'` leaves a nonempty
node with exactly the same Bellman value. -/
theorem rbmW_boundprune_sound (cs : List PTree) (hne : cs ≠ []) (lb ub : PTree → ℝ)
    (hlb : ∀ c ∈ cs, lb c ≤ pval c) (hub : ∀ c ∈ cs, pval c ≤ ub c) :
    cs.filter (fun c => decide (¬ ∃ c' ∈ cs, ub c < lb c')) ≠ [] ∧
      pval (.maxN (cs.filter (fun c => decide (¬ ∃ c' ∈ cs, ub c < lb c')))) =
        pval (.maxN cs) := by
  set pr := cs.filter (fun c => decide (¬ ∃ c' ∈ cs, ub c < lb c')) with hpr
  obtain ⟨c, hc, hcv⟩ := exists_ML pval hne
  have hcp : c ∈ pr := by
    rw [hpr, List.mem_filter]
    refine ⟨hc, decide_eq_true ?_⟩
    rintro ⟨c', hc', hlt⟩
    have h1 := hlb c' hc'
    have h2 := hub c hc
    have h3 := le_ML pval hc'
    linarith
  have hprne : pr ≠ [] := List.ne_nil_of_mem hcp
  refine ⟨hprne, ?_⟩
  rw [pval_maxN', pval_maxN']
  refine le_antisymm (ML_le _ hprne _ fun x hx => le_ML pval (List.mem_filter.1 hx).1) ?_
  rw [← hcv]
  exact le_ML pval hcp

/-! ### Depth-3 separation (normalized, uniform chance weights, ±1 leaves) -/

def T1W : PTree :=
  .chance [(1/2, .maxN [.leaf 1, .leaf (-1)]), (1/2, .maxN [.leaf 1, .leaf (-1)])]
def T2W : PTree :=
  .chance [(1/2, .maxN [.leaf 1, .leaf 1]), (1/2, .maxN [.leaf (-1), .leaf (-1)])]
/-- chance → chance → decision. -/
def U1W : PTree := .chance [(1/2, T1W), (1/2, T1W)]
def U2W : PTree := .chance [(1/2, T2W), (1/2, T2W)]

lemma valid_maxN_leaves (a b : ℝ) : (PTree.maxN [.leaf a, .leaf b]).Valid := by
  refine (valid_maxN_iff _).2 ⟨List.cons_ne_nil _ _, fun c hc => ?_⟩
  simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
  rcases hc with rfl | rfl <;> exact valid_leaf _

lemma valid_half_pair (s t : PTree) (hs : s.Valid) (ht : t.Valid) :
    (PTree.chance [(1/2, s), (1/2, t)]).Valid := by
  refine (valid_chance_iff _).2 ⟨⟨fun x hx => ?_, by norm_num⟩, fun x hx => ?_⟩
  · simp only [List.mem_cons, List.not_mem_nil, or_false] at hx
    rcases hx with rfl | rfl <;> norm_num
  · simp only [List.mem_cons, List.not_mem_nil, or_false] at hx
    rcases hx with rfl | rfl
    · exact hs
    · exact ht

theorem U1W_valid : U1W.Valid :=
  valid_half_pair _ _ (valid_half_pair _ _ (valid_maxN_leaves _ _) (valid_maxN_leaves _ _))
    (valid_half_pair _ _ (valid_maxN_leaves _ _) (valid_maxN_leaves _ _))
theorem U2W_valid : U2W.Valid :=
  valid_half_pair _ _ (valid_half_pair _ _ (valid_maxN_leaves _ _) (valid_maxN_leaves _ _))
    (valid_half_pair _ _ (valid_maxN_leaves _ _) (valid_maxN_leaves _ _))

theorem pval_U1W : pval U1W = 1 := by
  simp only [U1W, T1W, pval_chance', EL_eq_map, pval_maxN', ML_pair, pval_leaf, List.map_cons,
    List.map_nil, List.sum_cons, List.sum_nil]
  norm_num

theorem pval_U2W : pval U2W = 0 := by
  simp only [U2W, T2W, pval_chance', EL_eq_map, pval_maxN', ML_pair, pval_leaf, List.map_cons,
    List.map_nil, List.sum_cons, List.sum_nil]
  norm_num

/-- **Depth-3 separation for `rbmW`.** The normalized `U1`/`U2` pair (identical terminal
payoff multisets, uniform chance weights, ±1 leaves) has Bellman values 1 vs 0 and `rbmW ≥ 1`. -/
theorem depth3_separation_rbmW :
    U1W.Valid ∧ U2W.Valid ∧ pval U1W = 1 ∧ pval U2W = 0 ∧ 1 ≤ rbmW U1W U2W := by
  refine ⟨U1W_valid, U2W_valid, pval_U1W, pval_U2W, ?_⟩
  have := rbmW_val_lip U1W U2W U1W_valid U2W_valid
  rw [pval_U1W, pval_U2W] at this
  norm_num at this
  exact this

end RBM
