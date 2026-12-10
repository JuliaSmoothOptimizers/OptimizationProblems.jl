# Compare each ADNLPModel against the CUTEst model named in the :url field of its meta.
#
# CUTEst is not a test dependency, so run this script in an environment that has
# CUTEst, ADNLPModels, NLPModels and (a dev'ed) OptimizationProblems, e.g.,
#
#   julia --project=<env> test/compare_cutest_adnlp.jl [name1 name2 ...]
#
# With no arguments, all problems with a SIF url are compared.
# NLS models are not compared here; see test/test-in-place-residual.jl.
using CUTEst, ADNLPModels, NLPModels, OptimizationProblems, LinearAlgebra, Random, Printf, Test

# All SIF file names mentioned in a url field, e.g.,
# "https://github.com/ralna/SIF/blob/master/BROWNDEN.SIF" -> ["BROWNDEN"].
sif_names(url) = [m.captures[1] for m in eachmatch(r"([A-Za-z0-9_]+)\.SIF\b"i, url)]

const checks = (:nvar, :ncon, :minimize, :x0, :lvar, :uvar, :lcon, :ucon, :obj, :grad, :cons)

struct Status
  ok::Dict{Symbol, Bool}
  details::Vector{String}
end

passed(status::Status) = all(values(status.ok))
failures(status::Status) = [c for c in checks if !get(status.ok, c, true)]

# Nonfinite values must match exactly: ±Inf with the same sign, and NaN with NaN so that
# evaluations outside the domain do not count as mismatches.
# Finite values are compared with a tolerance.
function same(a::Number, b::Number)
  isfinite(a) && isfinite(b) && return isapprox(a, b, rtol = 1e-8, atol = 1e-10)
  return (isnan(a) && isnan(b)) || a == b
end
function same(a::AbstractVector, b::AbstractVector)
  length(a) == length(b) || return false
  finite = isfinite.(a)
  finite == isfinite.(b) || return false
  all(same.(a[.!finite], b[.!finite])) || return false
  return isapprox(a[finite], b[finite], rtol = 1e-8, atol = 1e-10)
end
# Bounds may be ±Inf in one model and ±1e20 in CUTEst.
clamp_inf(v) = clamp.(v, -1e20, 1e20)

function compare(adnlp, cutenlp, rng)
  ok = Dict{Symbol, Bool}()
  details = String[]
  record(check, value, msg) = (ok[check] = value; value || push!(details, msg))

  record(:nvar, adnlp.meta.nvar == cutenlp.meta.nvar, "nvar: $(adnlp.meta.nvar) vs $(cutenlp.meta.nvar)")
  record(:ncon, adnlp.meta.ncon == cutenlp.meta.ncon, "ncon: $(adnlp.meta.ncon) vs $(cutenlp.meta.ncon)")
  # CUTEst always minimizes.
  record(:minimize, adnlp.meta.minimize, "ADNLPModel maximizes")
  # The remaining checks are only meaningful if both models have the same starting point.
  ok[:nvar] || return Status(ok, details)

  record(
    :x0,
    same(adnlp.meta.x0, cutenlp.meta.x0),
    @sprintf("‖Δx0‖∞ = %.3e", norm(adnlp.meta.x0 - cutenlp.meta.x0, Inf))
  )
  ok[:x0] || return Status(ok, details)
  for (check, a, b) in ((:lvar, adnlp.meta.lvar, cutenlp.meta.lvar), (:uvar, adnlp.meta.uvar, cutenlp.meta.uvar))
    record(check, same(clamp_inf(a), clamp_inf(b)), "$check differs at indices $(findall(.!same.(clamp_inf(a), clamp_inf(b))))")
  end
  if ok[:ncon] && adnlp.meta.ncon > 0
    for (check, a, b) in ((:lcon, adnlp.meta.lcon, cutenlp.meta.lcon), (:ucon, adnlp.meta.ucon, cutenlp.meta.ucon))
      record(check, same(clamp_inf(a), clamp_inf(b)), "$check differs at indices $(findall(.!same.(clamp_inf(a), clamp_inf(b))))")
    end
  end

  # Evaluate at the ADNLP starting point and at a random point near it, projected into the bounds.
  x0 = adnlp.meta.x0
  xr = clamp.(x0 .+ randn(rng, length(x0)) ./ 10, adnlp.meta.lvar, adnlp.meta.uvar)
  ok[:obj] = ok[:grad] = ok[:cons] = true
  for (label, x) in (("x0", x0), ("xrand", xr))
    fa, fc = obj(adnlp, x), obj(cutenlp, x)
    if !same(fa, fc)
      ok[:obj] = false
      push!(details, @sprintf("obj(%s): %.10e vs %.10e (ratio %.6g)", label, fa, fc, fa / fc))
    end
    ga, gc = grad(adnlp, x), grad(cutenlp, x)
    if !same(ga, gc)
      ok[:grad] = false
      push!(details, @sprintf("‖Δgrad(%s)‖∞ = %.3e", label, norm(ga - gc, Inf)))
    end
    if ok[:ncon] && adnlp.meta.ncon > 0
      ca, cc = cons(adnlp, x), cons(cutenlp, x)
      if !same(ca, cc)
        ok[:cons] = false
        push!(details, "cons($label) differs at indices $(findall(.!same.(ca, cc)))")
      end
    end
  end
  return Status(ok, details)
end

function compare_problem(name, sifname, scalable, rng)
  # Keep the SIF ordering of variables and constraints, as in the ADNLP models.
  cutenlp = CUTEstModel{Float64}(sifname; lvfirst = false, efirst = false, lfirst = false)
  try
    fadnlp = getfield(OptimizationProblems.ADNLPProblems, Symbol(name))
    # Only scalable problems are resized: in others, n may have a different meaning or be ignored.
    # Only obj, grad and cons are compared, so skip building Jacobian and Hessian structures.
    adnlp = scalable ? fadnlp(n = cutenlp.meta.nvar, matrix_free = true) : fadnlp(matrix_free = true)
    return compare(adnlp, cutenlp, rng)
  finally
    finalize(cutenlp)
  end
end

function main(args)
  rng = MersenneTwister(1234)
  meta = OptimizationProblems.meta
  problem_status = Dict{String, Status}()
  errors = Dict{String, String}()
  for row in eachrow(sort(meta, :name))
    name = row.name
    isempty(args) || name ∈ args || continue
    sifs = sif_names(row.url)
    isempty(sifs) && continue
    if row.implementation == :jump
      @info "skipping $name: no ADNLPModel"
      continue
    end
    length(sifs) > 1 && @warn "$name refers to several SIF files $sifs; using $(sifs[1])"
    println("Testing $name against $(sifs[1])")
    try
      status = compare_problem(name, uppercase(sifs[1]), row.variable_nvar, rng)
      problem_status[name] = status
      foreach(d -> println("  ", d), status.details)
    catch e
      errors[name] = first(sprint(showerror, e), 200)
      println("  ERROR: ", errors[name])
    end
  end

  nfail = count(!passed, values(problem_status))
  println()
  println("$(length(problem_status)) problems compared, $(length(problem_status) - nfail) agree, $nfail differ, $(length(errors)) errored")
  for name in sort(collect(keys(problem_status)))
    status = problem_status[name]
    passed(status) || println(rpad(name, 16), join(failures(status), ", "))
  end
  for name in sort(collect(keys(errors)))
    println(rpad(name, 16), "ERROR: ", errors[name])
  end

  # Problems that could not be compared count as mismatches.
  mismatches = sort([[name for (name, status) in problem_status if !passed(status)]; collect(keys(errors))])
  return mismatches
end

mismatches = main(ARGS)
@test length(mismatches) == 0
