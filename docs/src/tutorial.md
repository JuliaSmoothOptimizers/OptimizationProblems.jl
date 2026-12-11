# OptimizationProblems.jl Tutorial

In this tutorial, we will see how to access the problems in [JuMP](https://github.com/jump-dev/JuMP.jl) and [ADNLPModel](https://github.com/JuliaSmoothOptimizers/ADNLPModels.jl) syntax.
This package is subdivided in two submodules: `PureJuMP` for the JuMP problems, `ADNLPProblems` for the ADNLPModel problems.

## Problems in JuMP syntax: PureJuMP

The JuMP problems are an optional feature, so `JuMP` has to be added and loaded first.
``` @example ex1
using JuMP
```
You can obtain the list of problems currently defined with `OptimizationProblems.meta[!, :name]`.
``` @example ex1
using OptimizationProblems, OptimizationProblems.PureJuMP
problems = OptimizationProblems.meta[!, :name]
length(problems)
```
Then, it suffices to select any of this problem to get the JuMP model.
``` @example ex1
jump_model = zangwil3()
```
Note that certain problems are scalable, i.e., their size depends on parameters that can be modified. The list of those problems is available once again using `meta`:
``` @example ex1
var_problems = OptimizationProblems.meta[OptimizationProblems.meta.variable_nvar, :name]
length(var_problems)
```
Then, using the keyword `n`, it is possible to specify the targeted number of variables.
``` @example ex1
jump_model_12 = woods(n=12)
```
``` @example ex1
jump_model_120 = woods(n=120)
```
These problems can be converted as [NLPModels](https://github.com/JuliaSmoothOptimizers/NLPModels.jl) via [NLPModelsJuMP](https://github.com/JuliaSmoothOptimizers/NLPModelsJuMP.jl) to facilitate evaluating
objective, constraints and their derivatives.
``` @example ex1
using NLPModels, NLPModelsJuMP
nlp_model_120 = MathOptNLPModel(jump_model_120)
obj(nlp_model_120, zeros(120))
```

## Problems in ADNLPModel syntax: ADNLPProblems

This package also offers [ADNLPModel](https://github.com/JuliaSmoothOptimizers/ADNLPModels.jl) test problems. This is an optional dependency, so `ADNLPModels` has to be added first.
``` @example ex2
using ADNLPModels
```
You can obtain the list of problems currently defined with `OptimizationProblems.meta[!, :name]`:
``` @example ex2
using OptimizationProblems, OptimizationProblems.ADNLPProblems
problems = OptimizationProblems.meta[!, :name]
length(problems)
```
Similarly, to the PureJuMP models, it suffices to select any of these problems to get the model.
``` @example ex2
nlp = zangwil3()
```
Note that some of these problems are scalable, i.e., their size depends on some parameters that can be modified.
``` @example ex2
nlp_12 = woods(n=12)
```
``` @example ex2
nlp_120 = woods(n=120)
```
One of the advantages of these problems is that they are type-stable. Indeed, one can specify the output type with the keyword `type` as follows.
``` @example ex2
nlp16_12 = woods(n=12, type=Float16)
```
Then, all the API will be compatible with the specified type.
``` @example ex2
using NLPModels
obj(nlp16_12, zeros(Float16, 12))
```

### Nonlinear Least Squares Problems (NLS)

Some problems are classified as nonlinear least squares (NLS). These problems may provide both an `ADNLPModel` and an `ADNLSModel` implementation, and dispatch to one or the other using the `use_nls` keyword argument, see [`arglina`](https://github.com/JuliaSmoothOptimizers/OptimizationProblems.jl/blob/main/src/ADNLPProblems/arglina.jl) for a concrete example of this pattern.
Both models consistently return the same objective, ½‖F(x)‖².
Note that some other implementations (e.g., CUTEst) may define the objective as ‖F(x)‖² and/or mix both conventions across the problem suite.

Using `ADNLSModel` can be preferable when a solver exploits the least-squares structure directly (residual vector and Jacobian), which is often more efficient and numerically robust than treating the same problem as a generic nonlinear program (`ADNLPModel`).

To obtain the least squares model (`ADNLSModel`), use the `use_nls=true` keyword argument when constructing the problem:
``` @example ex2
lanczos1_nlp = lanczos1()
lanczos1_nls = lanczos1(use_nls=true)
typeof(lanczos1_nlp)
typeof(lanczos1_nls)
```

To list all NLS problems:
``` @example ex2
nls_problems = OptimizationProblems.meta[OptimizationProblems.meta.objtype .== :least_squares, :name]
```
To access the number of NLS equations for a problem:
``` @example ex2
OptimizationProblems.get_lanczos1_nls_nequ()
```