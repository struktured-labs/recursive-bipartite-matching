import RBM.Hierarchy

/-!
# Alternating Hausdorff / optimal-transport RBM on node-labeled trees (`rbmH`)

Node kinds are carried by the tree itself (`LTree`), so the Bellman operator is
node-labeled rather than depth-scheduled (closes the depth-only `ops` gap):
* `chance` nodes: value = sum of child values; distance = additive padded matching
  (optimal transport) with phantom cost `normH`;
* `maxN` nodes: value = max of child values and an outside option 0; distance =
  Hausdorff distance between the child sets **each augmented with the outside option**
  (an implicit `leaf 0`, whose distance to a child `c` is `normH c`).
* nodes of different kinds: `normH s + normH t` (routing through the empty tree).

Main results: `rbmH_pseudometric` (unconditional), `rbmH_val_lip` (Bellman values are
1-Lipschitz), `rbmH_maxN_eq_zero_of_mem` (a decision node is seen as a *set* of options:
duplicates, permutations and the outside option cost 0), the contrast `rbmR_replicate`
(additive `rbmR` grows linearly with duplicated actions), and `depth3_separation_rbmH`.
-/

noncomputable section
open Finset

namespace RBM

/-! ## Generic list max with outside option 0 -/

/-- `lmax f [c₁,…,cₙ] = max (f c₁, …, f cₙ, 0)`. -/
def lmax {α : Type*} (f : α → ℝ) : List α → ℝ
  | [] => 0
  | c :: cs => max (f c) (lmax f cs)

/-- Vector augmented with the outside option (index `none` ↦ 0). -/
def augV {m : ℕ} (a : Fin m → ℝ) : Option (Fin m) → ℝ
  | none => 0
  | some i => a i

section LMax
variable {α : Type*} (f : α → ℝ)

lemma lmax_nonneg : ∀ cs : List α, 0 ≤ lmax f cs
  | [] => le_rfl
  | _ :: cs => le_max_of_le_right (lmax_nonneg cs)

lemma lmax_ge : ∀ (cs : List α) (i : Fin cs.length), f (cs.get i) ≤ lmax f cs
  | _ :: _, ⟨0, _⟩ => le_max_left _ _
  | c :: cs, ⟨k + 1, hk⟩ => le_max_of_le_right (lmax_ge cs ⟨k, by simpa using hk⟩)

lemma lmax_le (C : ℝ) (hC : 0 ≤ C) : ∀ cs : List α,
    (∀ i : Fin cs.length, f (cs.get i) ≤ C) → lmax f cs ≤ C
  | [], _ => hC
  | c :: cs, h => max_le (h ⟨0, by simp⟩) (lmax_le C hC cs fun i => h i.succ)

lemma lmax_eq_sup' (cs : List α) :
    lmax f cs = univ.sup' univ_nonempty (augV fun i : Fin cs.length => f (cs.get i)) := by
  apply le_antisymm
  · refine lmax_le f _ ?_ cs fun i => ?_
    · exact le_sup' (augV fun i : Fin cs.length => f (cs.get i)) (mem_univ none)
    · exact le_sup' (augV fun i : Fin cs.length => f (cs.get i)) (mem_univ (some i))
  · refine sup'_le _ _ fun o _ => ?_
    cases o with
    | none => exact lmax_nonneg f cs
    | some i => exact lmax_ge f cs i

lemma foldl_max_eq : ∀ (cs : List α) (x : ℝ), 0 ≤ x →
    cs.foldl (fun acc c => max acc (f c)) x = max x (lmax f cs)
  | [], x, hx => by simp [lmax, hx]
  | c :: cs, x, hx => by
      rw [List.foldl_cons, foldl_max_eq cs _ (le_max_of_le_left hx)]
      simp [lmax, max_assoc]

lemma foldl_max_zero (cs : List α) : cs.foldl (fun acc c => max acc (f c)) 0 = lmax f cs := by
  rw [foldl_max_eq f cs 0 le_rfl, max_eq_right (lmax_nonneg f cs)]

end LMax

/-! ## Generic Hausdorff distance on finite nonempty index sets -/

section Haus
variable {I J K : Type*} [Fintype I] [Nonempty I] [Fintype J] [Nonempty J] [Fintype K] [Nonempty K]

/-- Directed Hausdorff: `max_i min_j f i j`. -/
def hdir (f : I → J → ℝ) : ℝ := univ.sup' univ_nonempty (fun i => univ.inf' univ_nonempty (f i))

/-- Symmetric Hausdorff. -/
def haus (f : I → J → ℝ) : ℝ := max (hdir f) (hdir (fun j i => f i j))

lemma hdir_exists (f : I → J → ℝ) (i : I) : ∃ j, f i j ≤ hdir f := by
  obtain ⟨j, -, hj⟩ := exists_mem_eq_inf' (univ_nonempty (α := J)) (f i)
  refine ⟨j, ?_⟩
  rw [← hj]
  exact le_sup' (fun i => univ.inf' univ_nonempty (f i)) (mem_univ i)

lemma hdir_le (f : I → J → ℝ) (C : ℝ) (h : ∀ i, ∃ j, f i j ≤ C) : hdir f ≤ C :=
  sup'_le _ _ fun i _ => by
    obtain ⟨j, hj⟩ := h i
    exact (inf'_le _ (mem_univ j)).trans hj

lemma le_hdir (f : I → J → ℝ) (i : I) (C : ℝ) (h : ∀ j, C ≤ f i j) : C ≤ hdir f :=
  (le_inf' _ _ fun j _ => h j).trans (le_sup' (fun i => univ.inf' univ_nonempty (f i)) (mem_univ i))

lemma hdir_nonneg (f : I → J → ℝ) (hf : ∀ i j, 0 ≤ f i j) : 0 ≤ hdir f :=
  le_hdir f (Classical.arbitrary I) 0 fun j => hf _ j

lemma haus_nonneg (f : I → J → ℝ) (hf : ∀ i j, 0 ≤ f i j) : 0 ≤ haus f :=
  le_max_of_le_left (hdir_nonneg f hf)

lemma haus_comm (f : I → J → ℝ) : haus (fun j i => f i j) = haus f := max_comm _ _

lemma haus_self (f : I → I → ℝ) (h0 : ∀ i, f i i = 0) (hf : ∀ i j, 0 ≤ f i j) : haus f = 0 :=
  le_antisymm (max_le (hdir_le _ 0 fun i => ⟨i, (h0 i).le⟩) (hdir_le _ 0 fun i => ⟨i, (h0 i).le⟩))
    (haus_nonneg f hf)

/-- **Hausdorff triangle inequality** (pointwise triangle on the cost functions suffices). -/
lemma haus_triangle (f : I → J → ℝ) (g : J → K → ℝ) (h : I → K → ℝ)
    (H : ∀ i j k, h i k ≤ f i j + g j k) : haus h ≤ haus f + haus g := by
  unfold haus
  refine max_le (hdir_le _ _ fun i => ?_) (hdir_le _ _ fun k => ?_)
  · obtain ⟨j, hj⟩ := hdir_exists f i
    obtain ⟨k, hk⟩ := hdir_exists g j
    exact ⟨k, (H i j k).trans (add_le_add (hj.trans (le_max_left _ _)) (hk.trans (le_max_left _ _)))⟩
  · obtain ⟨j, hj⟩ := hdir_exists (fun k j => g j k) k
    obtain ⟨i, hi⟩ := hdir_exists (fun j i => f i j) j
    exact ⟨i, (H i j k).trans (add_le_add (hi.trans (le_max_right _ _)) (hj.trans (le_max_right _ _)))⟩

lemma sup'_le_hdir_add (x : I → ℝ) (y : J → ℝ) (f : I → J → ℝ) (H : ∀ i j, x i ≤ f i j + y j) :
    univ.sup' univ_nonempty x ≤ hdir f + univ.sup' univ_nonempty y := by
  refine sup'_le _ _ fun i _ => ?_
  obtain ⟨j, hj⟩ := hdir_exists f i
  exact (H i j).trans (add_le_add hj (le_sup' y (mem_univ j)))

/-- Maxima are 1-Lipschitz for the Hausdorff distance. -/
lemma abs_sup'_sub_le_haus (x : I → ℝ) (y : J → ℝ) (f : I → J → ℝ)
    (H : ∀ i j, |x i - y j| ≤ f i j) :
    |univ.sup' univ_nonempty x - univ.sup' univ_nonempty y| ≤ haus f := by
  have h1 := sup'_le_hdir_add x y f fun i j => by linarith [(abs_sub_le_iff.1 (H i j)).1]
  have h2 := sup'_le_hdir_add y x (fun j i => f i j) fun j i => by
    linarith [(abs_sub_le_iff.1 (H i j)).2]
  have := le_max_left (hdir f) (hdir fun j i => f i j)
  have := le_max_right (hdir f) (hdir fun j i => f i j)
  unfold haus
  rw [abs_sub_le_iff]
  constructor <;> linarith

end Haus

/-! ## Hausdorff over children augmented with the outside option -/

section HausMin
variable {m n : ℕ}

/-- Cost matrix on children ∪ {outside option}: a child against the outside option costs its
phantom `a i` / `b j`, outside option against outside option costs 0. -/
def augW (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ) :
    Option (Fin m) → Option (Fin n) → ℝ
  | none, none => 0
  | some i, none => a i
  | none, some j => b j
  | some i, some j => W i j

/-- Hausdorff distance of the outside-option-augmented child sets. -/
def hausMin (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ) : ℝ := haus (augW W a b)

variable (W : Fin m → Fin n → ℝ) (a : Fin m → ℝ) (b : Fin n → ℝ)

lemma augW_transpose : (fun j i => augW W a b i j) = augW (fun j i => W i j) b a := by
  funext j i
  cases i <;> cases j <;> rfl

lemma hausMin_symm : hausMin (fun j i => W i j) b a = hausMin W a b := by
  unfold hausMin
  rw [← augW_transpose]
  exact haus_comm _

lemma augW_nonneg (hW : ∀ i j, 0 ≤ W i j) (ha : ∀ i, 0 ≤ a i) (hb : ∀ j, 0 ≤ b j) :
    ∀ i j, 0 ≤ augW W a b i j := by
  rintro (_ | i) (_ | j)
  · exact le_rfl
  · exact hb j
  · exact ha i
  · exact hW i j

lemma hausMin_nonneg (hW : ∀ i j, 0 ≤ W i j) (ha : ∀ i, 0 ≤ a i) (hb : ∀ j, 0 ≤ b j) :
    0 ≤ hausMin W a b :=
  haus_nonneg _ (augW_nonneg W a b hW ha hb)

lemma hausMin_diag_zero (W : Fin m → Fin m → ℝ) (a : Fin m → ℝ) (hW0 : ∀ i, W i i = 0)
    (hW : ∀ i j, 0 ≤ W i j) (ha : ∀ i, 0 ≤ a i) : hausMin W a a = 0 :=
  haus_self _ (by rintro (_ | i); · rfl
                  · exact hW0 i) (augW_nonneg W a a hW ha ha)

lemma hausMin_le_sup :
    hausMin W a b ≤ univ.sup' univ_nonempty (augV a) + univ.sup' univ_nonempty (augV b) := by
  have hA : 0 ≤ univ.sup' univ_nonempty (augV a) := le_sup' (augV a) (mem_univ none)
  have hB : 0 ≤ univ.sup' univ_nonempty (augV b) := le_sup' (augV b) (mem_univ none)
  unfold hausMin haus
  refine max_le (hdir_le _ _ fun o => ⟨none, ?_⟩) (hdir_le _ _ fun o => ⟨none, ?_⟩)
  · have : augW W a b o none = augV a o := by cases o <;> rfl
    rw [this]; linarith [le_sup' (augV a) (mem_univ o)]
  · have : augW W a b none o = augV b o := by cases o <;> rfl
    show augW W a b none o ≤ _
    rw [this]; linarith [le_sup' (augV b) (mem_univ o)]

lemma sup_le_hausMin_add (h : ∀ i j, a i ≤ W i j + b j) (hb : ∀ j, 0 ≤ b j) :
    univ.sup' univ_nonempty (augV a) ≤ hausMin W a b + univ.sup' univ_nonempty (augV b) := by
  refine (sup'_le_hdir_add (augV a) (augV b) (augW W a b) ?_).trans
    (add_le_add (le_max_left _ _) le_rfl)
  rintro (_ | i) (_ | j)
  · simp [augV, augW]
  · show (0 : ℝ) ≤ b j + b j; linarith [hb j]
  · show a i ≤ a i + 0; simp
  · exact h i j

lemma abs_sup_sub_le_hausMin (x : Fin m → ℝ) (y : Fin n → ℝ)
    (h1 : ∀ i j, |x i - y j| ≤ W i j) (h2 : ∀ i, |x i| ≤ a i) (h3 : ∀ j, |y j| ≤ b j) :
    |univ.sup' univ_nonempty (augV x) - univ.sup' univ_nonempty (augV y)| ≤ hausMin W a b := by
  refine abs_sup'_sub_le_haus _ _ _ ?_
  rintro (_ | i) (_ | j)
  · simp [augV, augW]
  · show |0 - y j| ≤ b j; simpa using h3 j
  · show |x i - 0| ≤ a i; simpa using h2 i
  · exact h1 i j

/-- Triangle inequality for the augmented Hausdorff layer, under exactly the same hypotheses
as the matching layer `paddedMin_triangle`. -/
theorem hausMin_triangle {p q r : ℕ} (W12 : Fin p → Fin q → ℝ) (W23 : Fin q → Fin r → ℝ)
    (W13 : Fin p → Fin r → ℝ) (α : Fin p → ℝ) (β : Fin q → ℝ) (γ : Fin r → ℝ)
    (h1 : ∀ i j l, W13 i l ≤ W12 i j + W23 j l)
    (h2 : ∀ i j, α i ≤ W12 i j + β j)
    (h3 : ∀ j l, γ l ≤ β j + W23 j l)
    (h4 : ∀ i l, W13 i l ≤ α i + γ l)
    (hβ : ∀ j, 0 ≤ β j) :
    hausMin W13 α γ ≤ hausMin W12 α β + hausMin W23 β γ := by
  refine haus_triangle _ _ _ ?_
  rintro (_ | i) (_ | j) (_ | l)
  · show (0 : ℝ) ≤ 0 + 0; simp
  · show γ l ≤ 0 + γ l; simp
  · show (0 : ℝ) ≤ β j + β j; linarith [hβ j]
  · exact h3 j l
  · show α i ≤ α i + 0; simp
  · exact h4 i l
  · exact h2 i j
  · exact h1 i j l

end HausMin

/-! ## Node-labeled trees -/

/-- Node-labeled game tree: terminal payoff, chance node (sum), or decision node (max with an
outside option 0). -/
inductive LTree where
  | leaf (v : ℝ)
  | chance (cs : List LTree)
  | maxN (cs : List LTree)

mutual
/-- Bellman value (node-labeled; no depth schedule). -/
def lval : LTree → ℝ
  | .leaf v => v
  | .chance cs => lvalC cs
  | .maxN cs => lvalM cs
def lvalC : List LTree → ℝ
  | [] => 0
  | c :: cs => lval c + lvalC cs
def lvalM : List LTree → ℝ
  | [] => 0
  | c :: cs => max (lval c) (lvalM cs)
end

mutual
/-- Recursive norm = distance to the outside option `leaf 0` (theorem `rbmH_leaf_zero`). -/
def normH : LTree → ℝ
  | .leaf v => |v|
  | .chance cs => normHC cs
  | .maxN cs => normHM cs
def normHC : List LTree → ℝ
  | [] => 0
  | c :: cs => normH c + normHC cs
def normHM : List LTree → ℝ
  | [] => 0
  | c :: cs => max (normH c) (normHM cs)
end

lemma lvalC_eq_map : ∀ cs, lvalC cs = (cs.map lval).sum
  | [] => by simp [lvalC]
  | c :: cs => by simp [lvalC, lvalC_eq_map cs]
lemma lvalM_eq_lmax : ∀ cs, lvalM cs = lmax lval cs
  | [] => rfl
  | c :: cs => by simp [lvalM, lmax, lvalM_eq_lmax cs]
lemma normHC_eq_map : ∀ cs, normHC cs = (cs.map normH).sum
  | [] => by simp [normHC]
  | c :: cs => by simp [normHC, normHC_eq_map cs]
lemma normHM_eq_lmax : ∀ cs, normHM cs = lmax normH cs
  | [] => rfl
  | c :: cs => by simp [normHM, lmax, normHM_eq_lmax cs]

/-- The value equations exactly as specified. -/
theorem lval_leaf (v : ℝ) : lval (.leaf v) = v := rfl
theorem lval_chance (cs : List LTree) : lval (.chance cs) = (cs.map lval).sum := by
  simp [lval, lvalC_eq_map]
theorem lval_maxN (cs : List LTree) :
    lval (.maxN cs) = cs.foldl (fun acc c => max acc (lval c)) 0 := by
  simp [lval, lvalM_eq_lmax, foldl_max_zero]
theorem normH_leaf (v : ℝ) : normH (.leaf v) = |v| := rfl
theorem normH_chance (cs : List LTree) : normH (.chance cs) = (cs.map normH).sum := by
  simp [normH, normHC_eq_map]
theorem normH_maxN (cs : List LTree) :
    normH (.maxN cs) = cs.foldl (fun acc c => max acc (normH c)) 0 := by
  simp [normH, normHM_eq_lmax, foldl_max_zero]

mutual
theorem normH_nonneg : ∀ t, 0 ≤ normH t
  | .leaf v => abs_nonneg v
  | .chance cs => normHC_nonneg cs
  | .maxN cs => normHM_nonneg cs
theorem normHC_nonneg : ∀ cs, 0 ≤ normHC cs
  | [] => le_rfl
  | c :: cs => add_nonneg (normH_nonneg c) (normHC_nonneg cs)
theorem normHM_nonneg : ∀ cs, 0 ≤ normHM cs
  | [] => le_rfl
  | _ :: cs => le_max_of_le_right (normHM_nonneg cs)
end

mutual
/-- `|V t| ≤ normH t`. -/
theorem lval_abs_le : ∀ t, |lval t| ≤ normH t
  | .leaf _ => le_rfl
  | .chance cs => lvalC_abs_le cs
  | .maxN cs => lvalM_abs_le cs
theorem lvalC_abs_le : ∀ cs, |lvalC cs| ≤ normHC cs
  | [] => by simp [lvalC, normHC]
  | c :: cs => (abs_add_le _ _).trans (add_le_add (lval_abs_le c) (lvalC_abs_le cs))
theorem lvalM_abs_le : ∀ cs, |lvalM cs| ≤ normHM cs
  | [] => by simp [lvalM, normHM]
  | c :: cs => abs_max_le_max_abs_abs.trans (max_le_max (lval_abs_le c) (lvalM_abs_le cs))
end

lemma normHC_eq_sum (cs : List LTree) : normHC cs = ∑ i : Fin cs.length, normH (cs.get i) := by
  rw [normHC_eq_map, ← List.sum_ofFn]; congr 1; exact (List.ofFn_getElem_eq_map _ _).symm

lemma lvalC_eq_sum (cs : List LTree) : lvalC cs = ∑ i : Fin cs.length, lval (cs.get i) := by
  rw [lvalC_eq_map, ← List.sum_ofFn]; congr 1; exact (List.ofFn_getElem_eq_map _ _).symm

lemma normHM_eq_sup' (cs : List LTree) :
    normHM cs = univ.sup' univ_nonempty (augV fun i : Fin cs.length => normH (cs.get i)) := by
  rw [normHM_eq_lmax, lmax_eq_sup']

lemma lvalM_eq_sup' (cs : List LTree) :
    lvalM cs = univ.sup' univ_nonempty (augV fun i : Fin cs.length => lval (cs.get i)) := by
  rw [lvalM_eq_lmax, lmax_eq_sup']

lemma sizeOf_get_lt_chance (cs : List LTree) (i : Fin cs.length) :
    sizeOf (cs.get i) < sizeOf (LTree.chance cs) := by
  have := List.sizeOf_lt_of_mem (List.get_mem cs i)
  simp only [LTree.chance.sizeOf_spec]
  omega

lemma sizeOf_get_lt_maxN (cs : List LTree) (i : Fin cs.length) :
    sizeOf (cs.get i) < sizeOf (LTree.maxN cs) := by
  have := List.sizeOf_lt_of_mem (List.get_mem cs i)
  simp only [LTree.maxN.sizeOf_spec]
  omega

/-! ## The distance -/

/-- **Alternating Hausdorff–OT RBM.** -/
def rbmH : LTree → LTree → ℝ
  | .leaf v, .leaf w => |v - w|
  | .leaf v, .chance ds => |v| + normH (.chance ds)
  | .leaf v, .maxN ds => |v| + normH (.maxN ds)
  | .chance cs, .leaf w => |w| + normH (.chance cs)
  | .chance cs, .chance ds =>
      paddedMin (fun (i : Fin cs.length) (j : Fin ds.length) => rbmH (cs.get i) (ds.get j))
        (fun i => normH (cs.get i)) (fun j => normH (ds.get j))
  | .chance cs, .maxN ds => normH (.chance cs) + normH (.maxN ds)
  | .maxN cs, .leaf w => |w| + normH (.maxN cs)
  | .maxN cs, .chance ds => normH (.maxN cs) + normH (.chance ds)
  | .maxN cs, .maxN ds =>
      hausMin (fun (i : Fin cs.length) (j : Fin ds.length) => rbmH (cs.get i) (ds.get j))
        (fun i => normH (cs.get i)) (fun j => normH (ds.get j))
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  all_goals
    first
    | (have := sizeOf_get_lt_chance cs i; have := sizeOf_get_lt_chance ds j; omega)
    | (have := sizeOf_get_lt_maxN cs i; have := sizeOf_get_lt_maxN ds j; omega)

/-- Node kind (0 leaf, 1 chance, 2 max). -/
def kind : LTree → ℕ
  | .leaf _ => 0
  | .chance _ => 1
  | .maxN _ => 2

/-- Nodes of different kinds are compared through the empty tree / outside option. -/
theorem rbmH_mixed (s t : LTree) (h : kind s ≠ kind t) : rbmH s t = normH s + normH t := by
  cases s <;> cases t <;> simp only [kind, ne_eq, not_true_eq_false] at h <;>
    rw [rbmH] <;> simp only [normH] <;> ring

theorem rbmH_nonneg : ∀ t1 t2, 0 ≤ rbmH t1 t2
  | .leaf v, .leaf w => by rw [rbmH]; exact abs_nonneg _
  | .leaf v, .chance ds => by rw [rbmH_mixed _ _ (by simp [kind])]; exact add_nonneg (normH_nonneg _) (normH_nonneg _)
  | .leaf v, .maxN ds => by rw [rbmH_mixed _ _ (by simp [kind])]; exact add_nonneg (normH_nonneg _) (normH_nonneg _)
  | .chance cs, .leaf w => by rw [rbmH_mixed _ _ (by simp [kind])]; exact add_nonneg (normH_nonneg _) (normH_nonneg _)
  | .chance cs, .chance ds => by
      rw [rbmH]
      exact paddedMin_nonneg _ _ _ (fun i j => rbmH_nonneg (cs.get i) (ds.get j))
        (fun _ => normH_nonneg _) (fun _ => normH_nonneg _)
  | .chance cs, .maxN ds => by rw [rbmH_mixed _ _ (by simp [kind])]; exact add_nonneg (normH_nonneg _) (normH_nonneg _)
  | .maxN cs, .leaf w => by rw [rbmH_mixed _ _ (by simp [kind])]; exact add_nonneg (normH_nonneg _) (normH_nonneg _)
  | .maxN cs, .chance ds => by rw [rbmH_mixed _ _ (by simp [kind])]; exact add_nonneg (normH_nonneg _) (normH_nonneg _)
  | .maxN cs, .maxN ds => by
      rw [rbmH]
      exact hausMin_nonneg _ _ _ (fun i j => rbmH_nonneg (cs.get i) (ds.get j))
        (fun _ => normH_nonneg _) (fun _ => normH_nonneg _)
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  all_goals
    first
    | (have := sizeOf_get_lt_chance cs i; have := sizeOf_get_lt_chance ds j; omega)
    | (have := sizeOf_get_lt_maxN cs i; have := sizeOf_get_lt_maxN ds j; omega)

theorem rbmH_self : ∀ t, rbmH t t = 0
  | .leaf v => by rw [rbmH]; simp
  | .chance cs => by
      rw [rbmH]
      exact paddedMin_diag_zero _ _ _ (fun i => rbmH_self (cs.get i))
        (fun i j => rbmH_nonneg _ _) (fun _ => normH_nonneg _) (fun _ => normH_nonneg _)
  | .maxN cs => by
      rw [rbmH]
      exact hausMin_diag_zero _ _ (fun i => rbmH_self (cs.get i))
        (fun i j => rbmH_nonneg _ _) (fun _ => normH_nonneg _)
termination_by t => sizeOf t
decreasing_by
  all_goals first
    | (have := sizeOf_get_lt_chance cs i; omega)
    | (have := sizeOf_get_lt_maxN cs i; omega)

theorem rbmH_symm : ∀ t1 t2, rbmH t1 t2 = rbmH t2 t1
  | .leaf v, .leaf w => by rw [rbmH, rbmH, abs_sub_comm]
  | .leaf v, .chance ds => by rw [rbmH_mixed _ _ (by simp [kind]), rbmH_mixed _ _ (by simp [kind]), add_comm]
  | .leaf v, .maxN ds => by rw [rbmH_mixed _ _ (by simp [kind]), rbmH_mixed _ _ (by simp [kind]), add_comm]
  | .chance cs, .leaf w => by rw [rbmH_mixed _ _ (by simp [kind]), rbmH_mixed _ _ (by simp [kind]), add_comm]
  | .chance cs, .chance ds => by
      rw [rbmH, rbmH]
      have hW : (fun (j : Fin ds.length) (i : Fin cs.length) => rbmH (ds.get j) (cs.get i))
          = fun j i => rbmH (cs.get i) (ds.get j) := by
        funext j i; exact rbmH_symm (ds.get j) (cs.get i)
      rw [hW]
      exact (paddedMin_transpose _ _ _).symm
  | .chance cs, .maxN ds => by rw [rbmH_mixed _ _ (by simp [kind]), rbmH_mixed _ _ (by simp [kind]), add_comm]
  | .maxN cs, .leaf w => by rw [rbmH_mixed _ _ (by simp [kind]), rbmH_mixed _ _ (by simp [kind]), add_comm]
  | .maxN cs, .chance ds => by rw [rbmH_mixed _ _ (by simp [kind]), rbmH_mixed _ _ (by simp [kind]), add_comm]
  | .maxN cs, .maxN ds => by
      rw [rbmH, rbmH]
      have hW : (fun (j : Fin ds.length) (i : Fin cs.length) => rbmH (ds.get j) (cs.get i))
          = fun j i => rbmH (cs.get i) (ds.get j) := by
        funext j i; exact rbmH_symm (ds.get j) (cs.get i)
      rw [hW]
      exact (hausMin_symm _ _ _).symm
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  all_goals
    first
    | (have := sizeOf_get_lt_chance cs i; have := sizeOf_get_lt_chance ds j; omega)
    | (have := sizeOf_get_lt_maxN cs i; have := sizeOf_get_lt_maxN ds j; omega)

/-- The phantom cost really is the distance to the outside option `leaf 0`. -/
theorem rbmH_leaf_zero : ∀ t, rbmH t (.leaf 0) = normH t
  | .leaf v => by rw [rbmH]; simp [normH]
  | .chance cs => by rw [rbmH]; simp
  | .maxN cs => by rw [rbmH]; simp

/-- Phantom triangle property (proved). -/
theorem rbmH_le_normH : ∀ s t, rbmH s t ≤ normH s + normH t
  | .leaf v, .leaf w => by rw [rbmH]; simp only [normH]; exact abs_sub _ _
  | .leaf v, .chance ds => (rbmH_mixed _ _ (by simp [kind])).le
  | .leaf v, .maxN ds => (rbmH_mixed _ _ (by simp [kind])).le
  | .chance cs, .leaf w => (rbmH_mixed _ _ (by simp [kind])).le
  | .chance cs, .chance ds => by
      rw [rbmH]
      have key := paddedMin_triangle (q := 0)
        (fun (i : Fin cs.length) (j : Fin 0) => j.elim0)
        (fun (j : Fin 0) (l : Fin ds.length) => j.elim0)
        (fun i l => rbmH (cs.get i) (ds.get l))
        (fun i => normH (cs.get i)) (fun j => j.elim0) (fun l => normH (ds.get l))
        (fun _ j _ => j.elim0) (fun _ j => j.elim0) (fun j _ => j.elim0)
        (fun i l => rbmH_le_normH (cs.get i) (ds.get l)) (fun j => j.elim0)
      rw [paddedMin_right_empty _ _ _ rfl, paddedMin_left_empty _ _ _ rfl] at key
      simpa only [normH, normHC_eq_sum] using key
  | .chance cs, .maxN ds => (rbmH_mixed _ _ (by simp [kind])).le
  | .maxN cs, .leaf w => (rbmH_mixed _ _ (by simp [kind])).le
  | .maxN cs, .chance ds => (rbmH_mixed _ _ (by simp [kind])).le
  | .maxN cs, .maxN ds => by
      rw [rbmH]
      simp only [normH, normHM_eq_sup']
      exact hausMin_le_sup _ _ _
termination_by s t => sizeOf s + sizeOf t
decreasing_by
  have := sizeOf_get_lt_chance cs i
  have := sizeOf_get_lt_chance ds l
  omega

/-- Phantom cost is 1-Lipschitz (proved). -/
theorem normH_le_rbmH_add : ∀ s t, normH s ≤ rbmH s t + normH t
  | .leaf v, .leaf w => by rw [rbmH]; simp only [normH]; linarith [abs_sub_abs_le_abs_sub v w]
  | .leaf v, .chance ds => by rw [rbmH_mixed _ _ (by simp [kind])]; linarith [normH_nonneg (.chance ds)]
  | .leaf v, .maxN ds => by rw [rbmH_mixed _ _ (by simp [kind])]; linarith [normH_nonneg (.maxN ds)]
  | .chance cs, .leaf w => by rw [rbmH_mixed _ _ (by simp [kind])]; linarith [normH_nonneg (.leaf w)]
  | .chance cs, .chance ds => by
      rw [rbmH]
      have key := paddedMin_triangle (r := 0)
        (fun i j => rbmH (cs.get i) (ds.get j))
        (fun (j : Fin ds.length) (l : Fin 0) => l.elim0)
        (fun (i : Fin cs.length) (l : Fin 0) => l.elim0)
        (fun i => normH (cs.get i)) (fun j => normH (ds.get j)) (fun l => l.elim0)
        (fun _ _ l => l.elim0) (fun i j => normH_le_rbmH_add (cs.get i) (ds.get j))
        (fun _ l => l.elim0) (fun _ l => l.elim0) (fun _ => normH_nonneg _)
      rw [paddedMin_right_empty _ _ _ rfl, paddedMin_right_empty _ _ _ rfl] at key
      simpa only [normH, normHC_eq_sum] using key
  | .chance cs, .maxN ds => by rw [rbmH_mixed _ _ (by simp [kind])]; linarith [normH_nonneg (.maxN ds)]
  | .maxN cs, .leaf w => by rw [rbmH_mixed _ _ (by simp [kind])]; linarith [normH_nonneg (.leaf w)]
  | .maxN cs, .chance ds => by rw [rbmH_mixed _ _ (by simp [kind])]; linarith [normH_nonneg (.chance ds)]
  | .maxN cs, .maxN ds => by
      rw [rbmH]
      simp only [normH, normHM_eq_sup']
      exact sup_le_hausMin_add _ _ _ (fun i j => normH_le_rbmH_add (cs.get i) (ds.get j))
        (fun _ => normH_nonneg _)
termination_by s t => sizeOf s + sizeOf t
decreasing_by
  all_goals
    first
    | (have := sizeOf_get_lt_chance cs i; have := sizeOf_get_lt_chance ds j; omega)
    | (have := sizeOf_get_lt_maxN cs i; have := sizeOf_get_lt_maxN ds j; omega)

theorem rbmH_triangle_mixed (t1 t2 t3 : LTree) (h : ¬ (kind t1 = kind t2 ∧ kind t2 = kind t3)) :
    rbmH t1 t3 ≤ rbmH t1 t2 + rbmH t2 t3 := by
  by_cases h13 : kind t1 = kind t3
  · have h12 : kind t1 ≠ kind t2 := fun e => h ⟨e, by omega⟩
    have h23 : kind t2 ≠ kind t3 := by omega
    rw [rbmH_mixed _ _ h12, rbmH_mixed _ _ h23]
    linarith [rbmH_le_normH t1 t3, normH_nonneg t2]
  · rw [rbmH_mixed _ _ h13]
    by_cases h12 : kind t1 = kind t2
    · have h23 : kind t2 ≠ kind t3 := by omega
      rw [rbmH_mixed _ _ h23]
      linarith [normH_le_rbmH_add t1 t2]
    · rw [rbmH_mixed _ _ h12]
      have := normH_le_rbmH_add t3 t2
      rw [rbmH_symm t3 t2] at this
      linarith

/-- **Unconditional triangle inequality.** -/
theorem rbmH_triangle : ∀ t1 t2 t3, rbmH t1 t3 ≤ rbmH t1 t2 + rbmH t2 t3
  | .leaf v, .leaf w, .leaf u => by simp only [rbmH]; exact abs_sub_le v w u
  | .leaf v, .leaf w, .chance es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .leaf v, .leaf w, .maxN es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .leaf v, .chance ds, .leaf u => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .leaf v, .chance ds, .chance es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .leaf v, .chance ds, .maxN es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .leaf v, .maxN ds, .leaf u => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .leaf v, .maxN ds, .chance es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .leaf v, .maxN ds, .maxN es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .chance cs, .leaf w, .leaf u => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .chance cs, .leaf w, .chance es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .chance cs, .leaf w, .maxN es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .chance cs, .chance ds, .leaf u => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .chance cs, .chance ds, .chance es => by
      rw [rbmH, rbmH, rbmH]
      exact paddedMin_triangle _ _ _ _ _ _
        (fun i j l => rbmH_triangle (cs.get i) (ds.get j) (es.get l))
        (fun i j => normH_le_rbmH_add _ _)
        (fun j l => by rw [rbmH_symm (ds.get j)]; linarith [normH_le_rbmH_add (es.get l) (ds.get j)])
        (fun i l => rbmH_le_normH _ _)
        (fun _ => normH_nonneg _)
  | .chance cs, .chance ds, .maxN es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .chance cs, .maxN ds, .leaf u => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .chance cs, .maxN ds, .chance es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .chance cs, .maxN ds, .maxN es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .maxN cs, .leaf w, .leaf u => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .maxN cs, .leaf w, .chance es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .maxN cs, .leaf w, .maxN es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .maxN cs, .chance ds, .leaf u => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .maxN cs, .chance ds, .chance es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .maxN cs, .chance ds, .maxN es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .maxN cs, .maxN ds, .leaf u => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .maxN cs, .maxN ds, .chance es => rbmH_triangle_mixed _ _ _ (by simp [kind])
  | .maxN cs, .maxN ds, .maxN es => by
      rw [rbmH, rbmH, rbmH]
      exact hausMin_triangle _ _ _ _ _ _
        (fun i j l => rbmH_triangle (cs.get i) (ds.get j) (es.get l))
        (fun i j => normH_le_rbmH_add _ _)
        (fun j l => by rw [rbmH_symm (ds.get j)]; linarith [normH_le_rbmH_add (es.get l) (ds.get j)])
        (fun i l => rbmH_le_normH _ _)
        (fun _ => normH_nonneg _)
termination_by t1 t2 t3 => sizeOf t1 + sizeOf t2 + sizeOf t3
decreasing_by
  all_goals
    first
    | (have := sizeOf_get_lt_chance cs i; have := sizeOf_get_lt_chance ds j; have := sizeOf_get_lt_chance es l; omega)
    | (have := sizeOf_get_lt_maxN cs i; have := sizeOf_get_lt_maxN ds j; have := sizeOf_get_lt_maxN es l; omega)

/-- **`rbmH` is a pseudometric** on node-labeled trees. -/
theorem rbmH_pseudometric :
    (∀ t1 t2, 0 ≤ rbmH t1 t2) ∧ (∀ t, rbmH t t = 0) ∧ (∀ t1 t2, rbmH t1 t2 = rbmH t2 t1) ∧
    (∀ t1 t2 t3, rbmH t1 t3 ≤ rbmH t1 t2 + rbmH t2 t3) :=
  ⟨rbmH_nonneg, rbmH_self, rbmH_symm, rbmH_triangle⟩

/-! ## Bellman values are 1-Lipschitz -/

theorem val_lip_mixed (s t : LTree) (h : kind s ≠ kind t) : |lval s - lval t| ≤ rbmH s t := by
  rw [rbmH_mixed _ _ h]
  exact (abs_sub _ _).trans (add_le_add (lval_abs_le _) (lval_abs_le _))

/-- **Value bound**: `|V t₁ - V t₂| ≤ rbmH t₁ t₂` for arbitrary node-labeled trees. -/
theorem rbmH_val_lip : ∀ s t, |lval s - lval t| ≤ rbmH s t
  | .leaf v, .leaf w => by rw [rbmH]; simp [lval]
  | .leaf v, .chance ds => val_lip_mixed _ _ (by simp [kind])
  | .leaf v, .maxN ds => val_lip_mixed _ _ (by simp [kind])
  | .chance cs, .leaf w => val_lip_mixed _ _ (by simp [kind])
  | .chance cs, .chance ds => by
      rw [rbmH]
      simp only [lval]
      rw [lvalC_eq_sum, lvalC_eq_sum]
      exact abs_sum_sub_le_paddedMin _ _ _ _ _
        (fun i j => rbmH_val_lip (cs.get i) (ds.get j))
        (fun i => lval_abs_le _) (fun j => lval_abs_le _)
  | .chance cs, .maxN ds => val_lip_mixed _ _ (by simp [kind])
  | .maxN cs, .leaf w => val_lip_mixed _ _ (by simp [kind])
  | .maxN cs, .chance ds => val_lip_mixed _ _ (by simp [kind])
  | .maxN cs, .maxN ds => by
      rw [rbmH]
      simp only [lval]
      rw [lvalM_eq_sup', lvalM_eq_sup']
      exact abs_sup_sub_le_hausMin _ _ _ _ _
        (fun i j => rbmH_val_lip (cs.get i) (ds.get j))
        (fun i => lval_abs_le _) (fun j => lval_abs_le _)
termination_by s t => sizeOf s + sizeOf t
decreasing_by
  all_goals
    first
    | (have := sizeOf_get_lt_chance cs i; have := sizeOf_get_lt_chance ds j; omega)
    | (have := sizeOf_get_lt_maxN cs i; have := sizeOf_get_lt_maxN ds j; omega)

/-- **Abstraction corollary**: replacing a state by a representative within `rbmH`-radius
`ε` misvalues it by at most `ε`; two members of the same radius-`ε` cluster differ
in value by at most `2ε`. -/
theorem rbmH_abstraction_value_error (t rep t' : LTree) (ε : ℝ)
    (h : rbmH t rep ≤ ε) (h' : rbmH t' rep ≤ ε) :
    |lval t - lval rep| ≤ ε ∧ |lval t - lval t'| ≤ 2 * ε := by
  refine ⟨(rbmH_val_lip t rep).trans h, ?_⟩
  have := rbmH_triangle t rep t'
  rw [rbmH_symm rep t'] at this
  linarith [rbmH_val_lip t t']

/-! ## Decision nodes are option *sets*: duplicates, permutations, outside option are free -/

/-- If two decision nodes offer the same set of options (as list membership), they are at
distance 0 — regardless of multiplicities or order. -/
theorem rbmH_maxN_eq_zero_of_mem (cs ds : List LTree) (h1 : ∀ c ∈ cs, c ∈ ds)
    (h2 : ∀ d ∈ ds, d ∈ cs) : rbmH (.maxN cs) (.maxN ds) = 0 := by
  rw [rbmH]
  refine le_antisymm ?_ (hausMin_nonneg _ _ _ (fun _ _ => rbmH_nonneg _ _)
    (fun _ => normH_nonneg _) (fun _ => normH_nonneg _))
  unfold hausMin haus
  refine max_le (hdir_le _ _ fun o => ?_) (hdir_le _ _ fun o => ?_)
  · cases o with
    | none => exact ⟨none, le_rfl⟩
    | some i =>
      obtain ⟨j, hj⟩ := List.mem_iff_get.1 (h1 _ (List.get_mem cs i))
      exact ⟨some j, by simp only [augW, hj, rbmH_self, le_refl]⟩
  · cases o with
    | none => exact ⟨none, le_rfl⟩
    | some j =>
      obtain ⟨i, hi⟩ := List.mem_iff_get.1 (h2 _ (List.get_mem ds j))
      exact ⟨some i, by simp only [augW, hi, rbmH_self, le_refl]⟩

/-- Duplicating an action is free. -/
theorem rbmH_maxN_dup (c : LTree) (cs : List LTree) :
    rbmH (.maxN (c :: c :: cs)) (.maxN (c :: cs)) = 0 :=
  rbmH_maxN_eq_zero_of_mem _ _ (by intro x hx; simp only [List.mem_cons] at hx ⊢; tauto)
    (by intro x hx; simp only [List.mem_cons] at hx ⊢; tauto)

/-- Any number `m ≥ 1` of copies of an action is at distance 0 from one copy. -/
theorem rbmH_maxN_replicate (c : LTree) (k : ℕ) :
    rbmH (.maxN (List.replicate (k + 1) c)) (.maxN [c]) = 0 :=
  rbmH_maxN_eq_zero_of_mem _ _ (by intro x hx; simp [List.mem_replicate] at hx ⊢; exact hx)
    (by intro x hx; simp at hx; simp [List.mem_replicate, hx])

/-- Reordering actions is free. -/
theorem rbmH_maxN_perm (cs ds : List LTree) (h : cs.Perm ds) : rbmH (.maxN cs) (.maxN ds) = 0 :=
  rbmH_maxN_eq_zero_of_mem _ _ (fun _ hc => h.mem_iff.1 hc) (fun _ hd => h.mem_iff.2 hd)

lemma leafSumL_replicate_one : ∀ k : ℕ, Tree.leafSumL (List.replicate k (.leaf 1)) = k
  | 0 => by simp [Tree.leafSumL]
  | k + 1 => by
      rw [List.replicate_succ, Tree.leafSumL, leafSumL_replicate_one k]
      simp [Tree.leafSum]; ring

/-- **Contrast**: under the additive `rbmR`, `m = k+1` copies of the same action
are at distance `k = m - 1` from one copy — the move-count inflation that `rbmH` removes. -/
theorem rbmR_replicate (k : ℕ) :
    rbmR (.node (List.replicate (k + 1) (.leaf 1))) (.node [.leaf 1]) = k := by
  apply le_antisymm
  · rw [rbmR]
    refine (paddedMin_le_id _ _ _).trans (le_of_eq ?_)
    simp only [List.length_replicate, List.length_cons, List.length_nil, zero_add]
    rw [show max (k + 1) 1 = k + 1 by omega, Finset.sum_range_succ']
    rw [Finset.sum_congr rfl (g := fun _ => (1 : ℝ)) ?_]
    · simp [padEntry, rbmR]
    · intro i hi
      simp only [Finset.mem_range] at hi
      have h1 : i + 1 < k + 1 := by omega
      have h2 : ¬ i + 1 < 1 := by omega
      simp [padEntry, h1, h2, mass]
  · have := leafSum_lip (.node (List.replicate (k + 1) (.leaf 1))) (.node [.leaf 1])
    simp only [Tree.leafSum, leafSumL_replicate_one, Tree.leafSumL] at this
    have e : ((k + 1 : ℕ) : ℝ) - (1 + 0) = k := by push_cast; ring
    rw [e, abs_of_nonneg (Nat.cast_nonneg k)] at this
    exact this

theorem rbmH_vs_rbmR_dup (k : ℕ) :
    rbmH (.maxN (List.replicate (k + 1) (.leaf 1))) (.maxN [.leaf 1]) = 0 ∧
    rbmR (.node (List.replicate (k + 1) (.leaf 1))) (.node [.leaf 1]) = k :=
  ⟨rbmH_maxN_replicate _ k, rbmR_replicate k⟩

/-- The empty decision node is the outside option itself. -/
theorem rbmH_maxN_nil_leaf_zero : rbmH (.maxN []) (.leaf 0) = 0 := by
  rw [rbmH_leaf_zero]; rfl

/-- Adding the outside option `leaf 0` as an explicit action is free. -/
theorem rbmH_maxN_leaf_zero (cs : List LTree) : rbmH (.maxN (.leaf 0 :: cs)) (.maxN cs) = 0 := by
  rw [rbmH]
  refine le_antisymm ?_ (hausMin_nonneg _ _ _ (fun _ _ => rbmH_nonneg _ _)
    (fun _ => normH_nonneg _) (fun _ => normH_nonneg _))
  unfold hausMin haus
  refine max_le (hdir_le _ _ fun o => ?_) (hdir_le _ _ fun o => ?_)
  · rcases o with _ | ⟨_ | k, hk⟩
    · exact ⟨none, le_rfl⟩
    · exact ⟨none, by simp [augW, normH]⟩
    · refine ⟨some ⟨k, by simpa using hk⟩, ?_⟩
      show rbmH ((LTree.leaf 0 :: cs).get ⟨k + 1, hk⟩) (cs.get ⟨k, _⟩) ≤ 0
      simp [rbmH_self]
  · rcases o with _ | ⟨k, hk⟩
    · exact ⟨none, le_rfl⟩
    · refine ⟨some ⟨k + 1, by simpa using hk⟩, ?_⟩
      show rbmH ((LTree.leaf 0 :: cs).get ⟨k + 1, _⟩) (cs.get ⟨k, hk⟩) ≤ 0
      simp [rbmH_self]

/-! ## Forgetting labels -/

mutual
/-- Forget node labels (both node kinds become `Tree.node`). -/
def toTree : LTree → Tree
  | .leaf v => .leaf v
  | .chance cs => .node (toTreeL cs)
  | .maxN cs => .node (toTreeL cs)
def toTreeL : List LTree → List Tree
  | [] => []
  | c :: cs => toTree c :: toTreeL cs
end

/-! ## Depth-3 separation for `rbmH` -/

/-- `T1 = chance[max[1,-1], max[1,-1]]`, `T2 = chance[max[1,1], max[-1,-1]]`. -/
def T1H : LTree := .chance [.maxN [.leaf 1, .leaf (-1)], .maxN [.leaf 1, .leaf (-1)]]
def T2H : LTree := .chance [.maxN [.leaf 1, .leaf 1], .maxN [.leaf (-1), .leaf (-1)]]
/-- chance → chance → decision. -/
def U1H : LTree := .chance [T1H, T1H]
def U2H : LTree := .chance [T2H, T2H]

theorem toTree_U1H : toTree U1H = U1 := by
  simp [toTree, toTreeL, U1H, T1H, U1, T1]
theorem toTree_U2H : toTree U2H = U2 := by
  simp [toTree, toTreeL, U2H, T2H, U2, T2]

theorem lval_U1H : lval U1H = 4 := by
  simp [U1H, T1H, lval, lvalC, lvalM]; norm_num
theorem lval_U2H : lval U2H = 2 := by
  simp [U2H, T2H, lval, lvalC, lvalM]; norm_num

lemma rbmH_max_a : 1 ≤ rbmH (.maxN [.leaf 1, .leaf (-1)]) (.maxN [.leaf 1, .leaf 1]) := by
  rw [rbmH]
  unfold hausMin haus
  refine le_max_of_le_left (le_hdir _ (some ⟨1, by simp⟩) 1 fun o => ?_)
  rcases o with _ | ⟨j, hj⟩
  · simp [augW, normH]
  · simp only [List.length_cons, List.length_nil] at hj
    interval_cases j <;> simp [augW, rbmH] <;> norm_num

lemma rbmH_max_b : 1 ≤ rbmH (.maxN [.leaf 1, .leaf (-1)]) (.maxN [.leaf (-1), .leaf (-1)]) := by
  rw [rbmH]
  unfold hausMin haus
  refine le_max_of_le_left (le_hdir _ (some ⟨0, by simp⟩) 1 fun o => ?_)
  rcases o with _ | ⟨j, hj⟩
  · simp [augW, normH]
  · simp only [List.length_cons, List.length_nil] at hj
    interval_cases j <;> simp [augW, rbmH] <;> norm_num

theorem rbmH_T1H_T2H : 2 ≤ rbmH T1H T2H := by
  unfold T1H T2H
  rw [rbmH]
  refine le_trans (le_of_eq ?_) (paddedMin_ge_rows _ _ _ rfl (fun _ => 1) ?_)
  · norm_num [Finset.sum_range_succ]
  · intro i j hi hj
    simp only [List.length_cons, List.length_nil] at hi hj
    interval_cases i <;> interval_cases j
    · exact rbmH_max_a
    · exact rbmH_max_b
    · exact rbmH_max_a
    · exact rbmH_max_b

theorem rbmH_U1H_U2H : 4 ≤ rbmH U1H U2H := by
  unfold U1H U2H
  rw [rbmH]
  refine le_trans (le_of_eq ?_) (paddedMin_ge_rows _ _ _ rfl (fun _ => 2) ?_)
  · norm_num [Finset.sum_range_succ]
  · intro i j hi hj
    simp only [List.length_cons, List.length_nil] at hi hj
    interval_cases i <;> interval_cases j <;> exact rbmH_T1H_T2H

/-- **Depth-3 separation for `rbmH`.** Forgetting labels gives exactly the `U1`/`U2` pair of
`Hierarchy.lean` (terminal EMD 0, 1-step potential-aware EMD 0, equal mean EV), yet
`rbmH ≥ 4` and the Bellman values are 4 vs 2 (so the bound `|ΔV| = 2 ≤ rbmH` is consistent). -/
theorem depth3_separation_rbmH :
    toTree U1H = U1 ∧ toTree U2H = U2 ∧ emdCost y1 y2 = 0 ∧
    paEMD1 [T1, T1] [T2, T2] rfl = 0 ∧ U1.ev = U2.ev ∧
    4 ≤ rbmH U1H U2H ∧ lval U1H = 4 ∧ lval U2H = 2 :=
  ⟨toTree_U1H, toTree_U2H, U_terminal_emd_zero, U_paEMD1_zero, (depth3_separation).2.2.2.2.1,
    rbmH_U1H_U2H, lval_U1H, lval_U2H⟩

end RBM
