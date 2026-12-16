export hs87

function hs87(; n::Int = default_nvar, type::Type{T} = Float64, kwargs...) where {T}
  # ifelse lets sparsity tracers evaluate both branches.
  function f1(x)
    cost = ifelse(x < 300, 30 * x, 31 * x)
    outside = oftype(x, Inf)
    return ifelse(0 <= x, ifelse(x <= 400, cost, outside), outside)
  end

  function f2(x)
    cost = ifelse(x < 100, 28 * x, ifelse(x < 200, 29 * x, 30 * x))
    outside = oftype(x, Inf)
    return ifelse(0 <= x, ifelse(x <= 1000, cost, outside), outside)
  end
  function f(x)
    return f1(x[1]) + f2(x[2])
  end

  x0 = T[390, 1000, 419.5, 340.5, 198.175, 0.5]
  lvar = T[0, 0, 340, 340, -1000, 0]
  uvar = T[400, 1000, 420, 420, 10000, 0.5236]

  a = 131078 // 1000
  b = 148577 // 100000
  ci = 90798 // 100000
  d = cos(147588 // 100000)
  e = sin(147588 // 100000)

  function c!(cx, x)
    cx[1] =
      300 - x[1] - (1000 // 131078) * x[3] * x[4] * cos(b - x[6]) +
      ci * (1000 // 131078) * d * x[3]^2
    cx[2] =
      -x[2] - (1000 // 131078) * x[3] * x[4] * cos(b + x[6]) + ci * (1000 // 131078) * d * x[4]^2
    cx[3] =
      -x[5] - (1000 // 131078) * x[3] * x[4] * sin(b + x[6]) + ci * (1000 // 131078) * e * x[4]^2
    cx[4] =
      200 - (1000 // 131078) * x[3] * x[4] * sin(b - x[6]) + ci * (1000 // 131078) * e * x[3]^2
    return cx
  end
  lcon = zeros(T, 4)
  ucon = zeros(T, 4)
  return ADNLPModels.ADNLPModel!(f, x0, lvar, uvar, c!, lcon, ucon, name = "hs87"; kwargs...)
end
