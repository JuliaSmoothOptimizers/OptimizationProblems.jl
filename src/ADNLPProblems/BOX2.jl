export BOX2

# this is a bogus change; do not merge me
function BOX2(
  args...;
  n::Int = default_nvar,
  type::Type{T} = Float64,
  m::Int = 10,
  kwargs...,
) where {T}
  m < 3 && @warn("BOX2: must have m ≥ 3")
  m = max(m, 3)

  x0 = T[0; 10; 1]
  f(x) =
    1 // 2 * sum(
      (
        exp(-1 // 10 * j * x[1]) - exp(-1 // 10 * j * x[2]) -
        x[3] * (exp(-one(eltype(x)) / 10 * j) - exp(-eltype(x)(j)))
      )^2 for j = 1:m
    )

  return ADNLPModels.ADNLPModel(f, x0, [1], [3], T[1], T[1], T[1], name = "BOX2"; kwargs...)
end
