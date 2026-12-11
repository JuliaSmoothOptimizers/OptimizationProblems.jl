module ADNLPProblems

const default_nvar = 100

# The problems are defined in the extension OptimizationProblemsADNLPModelsExt,
# which is loaded together with ADNLPModels.
# This module only declares and exports the problem functions, i.e., the names exported by the
# problem files in this directory.
for file in readdir(@__DIR__)
  (endswith(file, ".jl") && file ≠ "ADNLPProblems.jl") || continue
  path = joinpath(@__DIR__, file)
  include_dependency(path)
  for line in eachline(path)
    startswith(line, "export ") || continue
    for name in Symbol.(strip.(split(line[8:end], ",")))
      @eval begin
        function $name end
        export $name
      end
    end
  end
end

end
