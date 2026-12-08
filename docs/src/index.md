# StanSample

StanSample.jl wraps `cmdstan`'s `sample` method to generate draws from a
Stan Language Program. It is the primary workhorse in the StanJulia
ecosystem.

`CMDSTAN_HOME` is taken from the environment variable `CMDSTAN` (or
`JULIA_CMDSTAN_HOME`); use `set_cmdstan_home!` to set it otherwise.
StanSample re-exports StanBase.

## API

```@autodocs
Modules = [StanSample]
```
