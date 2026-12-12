module OptimizationProblemsADNLPModelsExt

import ADNLPModels
using LinearAlgebra, SparseArrays, SpecialFunctions
import OptimizationProblems: @adjust_nvar_warn
using OptimizationProblems: ADNLPProblems
import OptimizationProblems.ADNLPProblems: default_nvar

# Import the functions declared in ADNLPProblems so that the problem files add methods to them.
for name in names(ADNLPProblems)
  name == :ADNLPProblems && continue
  @eval import OptimizationProblems.ADNLPProblems: $name
end

const src_path = joinpath(@__DIR__, "..", "src", "ADNLPProblems")
const data_path = joinpath(@__DIR__, "..", "data")

reshape_array(a, dims) = reshape(a, dims)

const _data_loaded = Dict{Symbol, Ref{Bool}}()
const _data_locks = Dict{Symbol, ReentrantLock}()

function _ensure_data!(key::Symbol, relpath::AbstractString)
  flag = get!(_data_loaded, key, Ref(false))
  flag[] && return
  lck = get!(_data_locks, key, ReentrantLock())
  lock(lck) do
    flag[] && return
    Base.include(@__MODULE__, joinpath(data_path, relpath))
    flag[] = true
  end
  return
end

for file in readdir(src_path)
  if endswith(file, ".jl") && file ≠ "ADNLPProblems.jl"
    include(joinpath(src_path, file))
  end
end

end
