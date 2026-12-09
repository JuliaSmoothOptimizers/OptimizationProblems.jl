export biggs6

function biggs6(; use_nls::Bool = false, kwargs...)
  model = use_nls ? :nls : :nlp
  return biggs6(Val(model); kwargs...)
end

function biggs6(
  ::Val{:nlp};
  n::Int = default_nvar,
  type::Type{T} = Float64,
  m::Int = 13,
  kwargs...,
) where {T}
  m = max(6, m)
  z = [i // 10 for i = 1:m]
  y = T[exp(-zi) - 5 * exp(-10 * zi) + 3 * exp(-4 * zi) for zi in z]
  function f(x; m = m, z = z, y = y)
    return 1 // 2 * sum(
      (x[3] * exp(-x[1] * z[i]) - x[4] * exp(-x[2] * z[i]) + x[6] * exp(-x[5] * z[i]) - y[i])^2 for
      i = 1:m
    )
  end
  x0 = ones(T, 6)
  x0[2] = 2
  return ADNLPModels.ADNLPModel(f, x0, name = "biggs6"; kwargs...)
end

function biggs6(
  ::Val{:nls};
  n::Int = default_nvar,
  type::Type{T} = Float64,
  m::Int = 13,
  kwargs...,
) where {T}
  m = max(6, m)
  z = [i // 10 for i = 1:m]
  y = T[exp(-zi) - 5 * exp(-10 * zi) + 3 * exp(-4 * zi) for zi in z]
  function F!(r, x; m = m, z = z, y = y)
    for i = 1:m
      r[i] = x[3] * exp(-x[1] * z[i]) - x[4] * exp(-x[2] * z[i]) + x[6] * exp(-x[5] * z[i]) - y[i]
    end
    return r
  end
  x0 = ones(T, 6)
  x0[2] = 2
  return ADNLPModels.ADNLSModel!(F!, x0, m, name = "biggs6-nls"; kwargs...)
end
