import Std

namespace ProductProbe

theorem natural : (6 : Nat) * 7 = 3 * 14 := by rfl
theorem nonnegative : (-6 : Int) * (-7) = 3 * 14 := by rfl
theorem negative : (-6 : Int) * 7 = 3 * (-14) := by rfl
theorem symbolic (a : Nat) : a * (0 + 1) = a * 1 := by rfl

end ProductProbe
