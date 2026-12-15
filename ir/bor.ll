%Result = type opaque
%Qubit = type opaque

@0 = internal constant [4 x i8] c"0_a\00"
@1 = internal constant [6 x i8] c"1_a0r\00"
@2 = internal constant [6 x i8] c"2_a1r\00"
@3 = internal constant [6 x i8] c"3_a2r\00"
@4 = internal constant [6 x i8] c"4_a3r\00"
@5 = internal constant [6 x i8] c"5_a4r\00"
@6 = internal constant [6 x i8] c"6_a5r\00"
@7 = internal constant [6 x i8] c"7_a6r\00"
@8 = internal constant [6 x i8] c"8_a7r\00"
@9 = internal constant [6 x i8] c"9_a8r\00"
@10 = internal constant [7 x i8] c"10_a9r\00"
@11 = internal constant [8 x i8] c"11_a10r\00"
@12 = internal constant [8 x i8] c"12_a11r\00"
@13 = internal constant [8 x i8] c"13_a12r\00"
@14 = internal constant [8 x i8] c"14_a13r\00"
@15 = internal constant [8 x i8] c"15_a14r\00"
@16 = internal constant [8 x i8] c"16_a15r\00"
@17 = internal constant [8 x i8] c"17_a16r\00"
@18 = internal constant [8 x i8] c"18_a17r\00"
@19 = internal constant [8 x i8] c"19_a18r\00"
@20 = internal constant [8 x i8] c"20_a19r\00"
@21 = internal constant [8 x i8] c"21_a20r\00"
@22 = internal constant [8 x i8] c"22_a21r\00"
@23 = internal constant [8 x i8] c"23_a22r\00"
@24 = internal constant [8 x i8] c"24_a23r\00"
@25 = internal constant [8 x i8] c"25_a24r\00"
@26 = internal constant [8 x i8] c"26_a25r\00"
@27 = internal constant [8 x i8] c"27_a26r\00"
@28 = internal constant [8 x i8] c"28_a27r\00"
@29 = internal constant [8 x i8] c"29_a28r\00"
@30 = internal constant [8 x i8] c"30_a29r\00"
@31 = internal constant [8 x i8] c"31_a30r\00"
@32 = internal constant [8 x i8] c"32_a31r\00"

define i64 @ENTRYPOINT__main() #0 {
block_0:
  call void @__quantum__rt__initialize(i8* null)
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 0 to %Qubit*), %Qubit* inttoptr (i64 32 to %Qubit*), %Qubit* inttoptr (i64 64 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 1 to %Qubit*), %Qubit* inttoptr (i64 33 to %Qubit*), %Qubit* inttoptr (i64 65 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 2 to %Qubit*), %Qubit* inttoptr (i64 34 to %Qubit*), %Qubit* inttoptr (i64 66 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 3 to %Qubit*), %Qubit* inttoptr (i64 35 to %Qubit*), %Qubit* inttoptr (i64 67 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 4 to %Qubit*), %Qubit* inttoptr (i64 36 to %Qubit*), %Qubit* inttoptr (i64 68 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 5 to %Qubit*), %Qubit* inttoptr (i64 37 to %Qubit*), %Qubit* inttoptr (i64 69 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 6 to %Qubit*), %Qubit* inttoptr (i64 38 to %Qubit*), %Qubit* inttoptr (i64 70 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 7 to %Qubit*), %Qubit* inttoptr (i64 39 to %Qubit*), %Qubit* inttoptr (i64 71 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 8 to %Qubit*), %Qubit* inttoptr (i64 40 to %Qubit*), %Qubit* inttoptr (i64 72 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 9 to %Qubit*), %Qubit* inttoptr (i64 41 to %Qubit*), %Qubit* inttoptr (i64 73 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 10 to %Qubit*), %Qubit* inttoptr (i64 42 to %Qubit*), %Qubit* inttoptr (i64 74 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 11 to %Qubit*), %Qubit* inttoptr (i64 43 to %Qubit*), %Qubit* inttoptr (i64 75 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 12 to %Qubit*), %Qubit* inttoptr (i64 44 to %Qubit*), %Qubit* inttoptr (i64 76 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 13 to %Qubit*), %Qubit* inttoptr (i64 45 to %Qubit*), %Qubit* inttoptr (i64 77 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 14 to %Qubit*), %Qubit* inttoptr (i64 46 to %Qubit*), %Qubit* inttoptr (i64 78 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 15 to %Qubit*), %Qubit* inttoptr (i64 47 to %Qubit*), %Qubit* inttoptr (i64 79 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 16 to %Qubit*), %Qubit* inttoptr (i64 48 to %Qubit*), %Qubit* inttoptr (i64 80 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 17 to %Qubit*), %Qubit* inttoptr (i64 49 to %Qubit*), %Qubit* inttoptr (i64 81 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 18 to %Qubit*), %Qubit* inttoptr (i64 50 to %Qubit*), %Qubit* inttoptr (i64 82 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 19 to %Qubit*), %Qubit* inttoptr (i64 51 to %Qubit*), %Qubit* inttoptr (i64 83 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 20 to %Qubit*), %Qubit* inttoptr (i64 52 to %Qubit*), %Qubit* inttoptr (i64 84 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 21 to %Qubit*), %Qubit* inttoptr (i64 53 to %Qubit*), %Qubit* inttoptr (i64 85 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 22 to %Qubit*), %Qubit* inttoptr (i64 54 to %Qubit*), %Qubit* inttoptr (i64 86 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 23 to %Qubit*), %Qubit* inttoptr (i64 55 to %Qubit*), %Qubit* inttoptr (i64 87 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 24 to %Qubit*), %Qubit* inttoptr (i64 56 to %Qubit*), %Qubit* inttoptr (i64 88 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 25 to %Qubit*), %Qubit* inttoptr (i64 57 to %Qubit*), %Qubit* inttoptr (i64 89 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 26 to %Qubit*), %Qubit* inttoptr (i64 58 to %Qubit*), %Qubit* inttoptr (i64 90 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 27 to %Qubit*), %Qubit* inttoptr (i64 59 to %Qubit*), %Qubit* inttoptr (i64 91 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 28 to %Qubit*), %Qubit* inttoptr (i64 60 to %Qubit*), %Qubit* inttoptr (i64 92 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 29 to %Qubit*), %Qubit* inttoptr (i64 61 to %Qubit*), %Qubit* inttoptr (i64 93 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 30 to %Qubit*), %Qubit* inttoptr (i64 62 to %Qubit*), %Qubit* inttoptr (i64 94 to %Qubit*))
  call void @__quantum__qis__ccx__body(%Qubit* inttoptr (i64 31 to %Qubit*), %Qubit* inttoptr (i64 63 to %Qubit*), %Qubit* inttoptr (i64 95 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 0 to %Qubit*), %Qubit* inttoptr (i64 64 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 1 to %Qubit*), %Qubit* inttoptr (i64 65 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 2 to %Qubit*), %Qubit* inttoptr (i64 66 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 3 to %Qubit*), %Qubit* inttoptr (i64 67 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 4 to %Qubit*), %Qubit* inttoptr (i64 68 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 5 to %Qubit*), %Qubit* inttoptr (i64 69 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 6 to %Qubit*), %Qubit* inttoptr (i64 70 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 7 to %Qubit*), %Qubit* inttoptr (i64 71 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 8 to %Qubit*), %Qubit* inttoptr (i64 72 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 9 to %Qubit*), %Qubit* inttoptr (i64 73 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 10 to %Qubit*), %Qubit* inttoptr (i64 74 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 11 to %Qubit*), %Qubit* inttoptr (i64 75 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 12 to %Qubit*), %Qubit* inttoptr (i64 76 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 13 to %Qubit*), %Qubit* inttoptr (i64 77 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 14 to %Qubit*), %Qubit* inttoptr (i64 78 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 15 to %Qubit*), %Qubit* inttoptr (i64 79 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 16 to %Qubit*), %Qubit* inttoptr (i64 80 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 17 to %Qubit*), %Qubit* inttoptr (i64 81 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 18 to %Qubit*), %Qubit* inttoptr (i64 82 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 19 to %Qubit*), %Qubit* inttoptr (i64 83 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 20 to %Qubit*), %Qubit* inttoptr (i64 84 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 21 to %Qubit*), %Qubit* inttoptr (i64 85 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 22 to %Qubit*), %Qubit* inttoptr (i64 86 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 23 to %Qubit*), %Qubit* inttoptr (i64 87 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 24 to %Qubit*), %Qubit* inttoptr (i64 88 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 25 to %Qubit*), %Qubit* inttoptr (i64 89 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 26 to %Qubit*), %Qubit* inttoptr (i64 90 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 27 to %Qubit*), %Qubit* inttoptr (i64 91 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 28 to %Qubit*), %Qubit* inttoptr (i64 92 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 29 to %Qubit*), %Qubit* inttoptr (i64 93 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 30 to %Qubit*), %Qubit* inttoptr (i64 94 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 31 to %Qubit*), %Qubit* inttoptr (i64 95 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 32 to %Qubit*), %Qubit* inttoptr (i64 64 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 33 to %Qubit*), %Qubit* inttoptr (i64 65 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 34 to %Qubit*), %Qubit* inttoptr (i64 66 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 35 to %Qubit*), %Qubit* inttoptr (i64 67 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 36 to %Qubit*), %Qubit* inttoptr (i64 68 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 37 to %Qubit*), %Qubit* inttoptr (i64 69 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 38 to %Qubit*), %Qubit* inttoptr (i64 70 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 39 to %Qubit*), %Qubit* inttoptr (i64 71 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 40 to %Qubit*), %Qubit* inttoptr (i64 72 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 41 to %Qubit*), %Qubit* inttoptr (i64 73 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 42 to %Qubit*), %Qubit* inttoptr (i64 74 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 43 to %Qubit*), %Qubit* inttoptr (i64 75 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 44 to %Qubit*), %Qubit* inttoptr (i64 76 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 45 to %Qubit*), %Qubit* inttoptr (i64 77 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 46 to %Qubit*), %Qubit* inttoptr (i64 78 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 47 to %Qubit*), %Qubit* inttoptr (i64 79 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 48 to %Qubit*), %Qubit* inttoptr (i64 80 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 49 to %Qubit*), %Qubit* inttoptr (i64 81 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 50 to %Qubit*), %Qubit* inttoptr (i64 82 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 51 to %Qubit*), %Qubit* inttoptr (i64 83 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 52 to %Qubit*), %Qubit* inttoptr (i64 84 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 53 to %Qubit*), %Qubit* inttoptr (i64 85 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 54 to %Qubit*), %Qubit* inttoptr (i64 86 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 55 to %Qubit*), %Qubit* inttoptr (i64 87 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 56 to %Qubit*), %Qubit* inttoptr (i64 88 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 57 to %Qubit*), %Qubit* inttoptr (i64 89 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 58 to %Qubit*), %Qubit* inttoptr (i64 90 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 59 to %Qubit*), %Qubit* inttoptr (i64 91 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 60 to %Qubit*), %Qubit* inttoptr (i64 92 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 61 to %Qubit*), %Qubit* inttoptr (i64 93 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 62 to %Qubit*), %Qubit* inttoptr (i64 94 to %Qubit*))
  call void @__quantum__qis__cx__body(%Qubit* inttoptr (i64 63 to %Qubit*), %Qubit* inttoptr (i64 95 to %Qubit*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 64 to %Qubit*), %Result* inttoptr (i64 0 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 65 to %Qubit*), %Result* inttoptr (i64 1 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 66 to %Qubit*), %Result* inttoptr (i64 2 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 67 to %Qubit*), %Result* inttoptr (i64 3 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 68 to %Qubit*), %Result* inttoptr (i64 4 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 69 to %Qubit*), %Result* inttoptr (i64 5 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 70 to %Qubit*), %Result* inttoptr (i64 6 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 71 to %Qubit*), %Result* inttoptr (i64 7 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 72 to %Qubit*), %Result* inttoptr (i64 8 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 73 to %Qubit*), %Result* inttoptr (i64 9 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 74 to %Qubit*), %Result* inttoptr (i64 10 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 75 to %Qubit*), %Result* inttoptr (i64 11 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 76 to %Qubit*), %Result* inttoptr (i64 12 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 77 to %Qubit*), %Result* inttoptr (i64 13 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 78 to %Qubit*), %Result* inttoptr (i64 14 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 79 to %Qubit*), %Result* inttoptr (i64 15 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 80 to %Qubit*), %Result* inttoptr (i64 16 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 81 to %Qubit*), %Result* inttoptr (i64 17 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 82 to %Qubit*), %Result* inttoptr (i64 18 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 83 to %Qubit*), %Result* inttoptr (i64 19 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 84 to %Qubit*), %Result* inttoptr (i64 20 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 85 to %Qubit*), %Result* inttoptr (i64 21 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 86 to %Qubit*), %Result* inttoptr (i64 22 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 87 to %Qubit*), %Result* inttoptr (i64 23 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 88 to %Qubit*), %Result* inttoptr (i64 24 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 89 to %Qubit*), %Result* inttoptr (i64 25 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 90 to %Qubit*), %Result* inttoptr (i64 26 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 91 to %Qubit*), %Result* inttoptr (i64 27 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 92 to %Qubit*), %Result* inttoptr (i64 28 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 93 to %Qubit*), %Result* inttoptr (i64 29 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 94 to %Qubit*), %Result* inttoptr (i64 30 to %Result*))
  call void @__quantum__qis__m__body(%Qubit* inttoptr (i64 95 to %Qubit*), %Result* inttoptr (i64 31 to %Result*))
  call void @__quantum__rt__array_record_output(i64 32, i8* getelementptr inbounds ([4 x i8], [4 x i8]* @0, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 0 to %Result*), i8* getelementptr inbounds ([6 x i8], [6 x i8]* @1, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 1 to %Result*), i8* getelementptr inbounds ([6 x i8], [6 x i8]* @2, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 2 to %Result*), i8* getelementptr inbounds ([6 x i8], [6 x i8]* @3, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 3 to %Result*), i8* getelementptr inbounds ([6 x i8], [6 x i8]* @4, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 4 to %Result*), i8* getelementptr inbounds ([6 x i8], [6 x i8]* @5, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 5 to %Result*), i8* getelementptr inbounds ([6 x i8], [6 x i8]* @6, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 6 to %Result*), i8* getelementptr inbounds ([6 x i8], [6 x i8]* @7, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 7 to %Result*), i8* getelementptr inbounds ([6 x i8], [6 x i8]* @8, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 8 to %Result*), i8* getelementptr inbounds ([6 x i8], [6 x i8]* @9, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 9 to %Result*), i8* getelementptr inbounds ([7 x i8], [7 x i8]* @10, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 10 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @11, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 11 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @12, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 12 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @13, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 13 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @14, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 14 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @15, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 15 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @16, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 16 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @17, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 17 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @18, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 18 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @19, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 19 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @20, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 20 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @21, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 21 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @22, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 22 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @23, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 23 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @24, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 24 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @25, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 25 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @26, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 26 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @27, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 27 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @28, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 28 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @29, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 29 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @30, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 30 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @31, i64 0, i64 0))
  call void @__quantum__rt__result_record_output(%Result* inttoptr (i64 31 to %Result*), i8* getelementptr inbounds ([8 x i8], [8 x i8]* @32, i64 0, i64 0))
  ret i64 0
}

declare void @__quantum__rt__initialize(i8*)

declare void @__quantum__qis__ccx__body(%Qubit*, %Qubit*, %Qubit*)

declare void @__quantum__qis__cx__body(%Qubit*, %Qubit*)

declare void @__quantum__qis__m__body(%Qubit*, %Result*) #1

declare void @__quantum__rt__array_record_output(i64, i8*)

declare void @__quantum__rt__result_record_output(%Result*, i8*)

attributes #0 = { "entry_point" "output_labeling_schema" "qir_profiles"="base_profile" "required_num_qubits"="480" "required_num_results"="32" }
attributes #1 = { "irreversible" }

; module flags

!llvm.module.flags = !{!0, !1, !2, !3}

!0 = !{i32 1, !"qir_major_version", i32 1}
!1 = !{i32 7, !"qir_minor_version", i32 0}
!2 = !{i32 1, !"dynamic_qubit_management", i1 false}
!3 = !{i32 1, !"dynamic_result_management", i1 false}
