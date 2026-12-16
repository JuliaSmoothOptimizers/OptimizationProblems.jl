import ADNLPModels
using NLPModels, NLPModelsJuMP, OptimizationProblems, Test

@testset "HS87 CUTEst formulation" begin
  for (label, nlp, T) in (
    ("ADNLPModels Float32", ADNLPProblems.hs87(type = Float32), Float32),
    ("ADNLPModels Float64", ADNLPProblems.hs87(), Float64),
    ("JuMP", MathOptNLPModel(PureJuMP.hs87()), Float64),
  )
    @testset "$label" begin
      x = T[150, 150, 370, 398, 11, 0.21]
      # Equality residuals for this point from CUTEst HS87.SIF.
      residuals = T[-86.78599043234423, 94.02919836450416, -33.36257157538055, 69.12677000863838]
      @test cons(nlp, x) - nlp.meta.lcon ≈ residuals
      @test grad(nlp, x) ≈ T[30, 29, 0, 0, 0, 0]
      @test obj(nlp, nlp.meta.x0) === T(42090)

      for (x1, x2, expected) in (
        (0, 0, 0),
        (299, 99, 11742),
        (300, 100, 12200),
        (300, 200, 15300),
        (400, 1000, 42400),
        (-1, 100, Inf),
        (401, 100, Inf),
        (300, -1, Inf),
        (300, 1001, Inf),
      )
        x[1], x[2] = x1, x2
        @test obj(nlp, x) === T(expected)
      end
    end
  end
end
