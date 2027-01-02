"""

stan_sample()

Draw from a StanJulia SampleModel (<: CmdStanModel.)

## Required argument
```julia
* `m <: CmdStanModels`                 # SampleModel
```

### Most frequently used keyword arguments
```julia
* `data`                               # Observations Dict or NamedTuple.
* `init`                               # Init Dict or NT (default: -2 to +2).
```

See extended help for other keyword arguments ( `??stan_sample` ).

### Returns
```julia
* `rc`                                 # Return code, 0 is success.
```

# Extended help

Each call starts from the default settings shown below. Keyword arguments apply
to that call only and are not remembered for the next one. Settings assigned
directly to a field, e.g. `m.num_samples = 500`, are reset as well: pass them as
keyword arguments instead. After the call the model holds the settings that were
used, which is what e.g. `read_samples()` relies on.

### Additional configuration keyword arguments
```julia
* `num_threads=1`                      # Number of C++ threads, only used if
                                       # `use_cpp_chains=true`.
* `check_num_chains=true`              # Check for C++ chains or Julia level chains
* `num_cpp_chains=1`                   # Update number of c++ chains.
* `num_julia_chains=1`                 # Update number of Julia chains.
                                       # Both initialized from num_chains

* `use_cpp_chains=false`               # Run num_chains on c++ level
                                       # Set to false to use Julia processes

* `num_chains=4`                       # Actual number of chains.
* `num_samples=1000`                   # Number of samples.
* `num_warmups=1000`                   # Number of warmup samples.
* `save_warmup=false`                  # Save warmup samples.

* `thin=1`                             # Set thinning value.
* `seed=-1`                            # Set seed value.
* `init_bound=2`                       # Bound for initial values, used for
                                       # all parameters if no `init` is given.

* `engaged=true`                       # Adaptation engaged.
* `gamma=0.05`                         # Adaptation regularization scale.
* `delta=0.8`                          # Adaptation target acceptance statistic.
* `kappa=0.75`                         # Adaptation relaxation exponent.
* `t0=10`                              # Adaptation iteration offset.
* `init_buffer=75`                     # Inital adaptation interval.
* `term_buffer=50`                     # Final fast adaptation interval.
* `window=25`                          # Initia; slow adaptation interval.

* `algorithm=:hmc`                     # Sampling algorithm.
* `engine=:nuts`                       # :nuts or :static.
* `max_depth=10`                       # Max tree depth, :nuts engine only.
* `int_time=2 * pi`                    # Integration time, :static engine only.

* `metric=:diag_e`                     # Geometry of manifold setting:
                                       # :diag_e, :unit_e or :dense_e.
* `metric_file=""`                     # Precompiled Euclidean metric.
* `stepsize=1.0`                       # Step size for discrete evolution
* `stepsize_jitter=0.0`                # Random jitter on step size ( [%] )

* `use_json=true`                      # Set to false for .R data files.

* `sig_figs=6`                         # Number of significant digits in output files

* `summary=true`                       # Create stansummary .csv file
* `print_summary=false`                # Display summary

* `show_logging=false`                 # Display log file refreshes in terminal
```

Note: Currently I do not suggest to use both C++ level chains and Julia
level chains. By default, based on  `use_cpp_chains` the `stan_sample()` 
method will set either `num_cpp_chains=num_chains; num_julia_chains=1` 
(the default) or `num_julia_chains=num_chains;num_cpp_chain=1`. Set the 
`check_num_chains` keyword argument in the call to `stan_sample()` to 
`false` to prevent this default behavior.

Threads on C++ level can be used in multiple ways, e.g. to run separate 
chains and to speed up certain operations. By default cmdstan uses a single 
thread, pass e.g. `num_threads=4` to use more. See the `graphs` subdirectory
in the RedCardsStudy in the Examples directory for an example.

Typically, a user should consider to generate outputs with sig_figs=18 so that
the f64's are uniquely identified. It will increase .csv sizes (and might affect
subsequent read times).

"""
function stan_run(m::T; kwargs...) where {T <: CmdStanModels}

    # Settings of a previous call should not affect this one (issue #82)
    reset_settings!(m)
    handle_keywords!(m, kwargs)

    # Diagnostics files requested?
    diagnostics = false
    if :diagnostics in keys(kwargs)
        diagnostics = kwargs[:diagnostics]
        setup_diagnostics(m, m.num_julia_chains)
    end

    # Remove existing sample files
    if m.use_cpp_chains
            sfile = m.output_base  * "_chain.csv"
            isfile(sfile) && rm(sfile)
    else
        for id in 1:m.num_julia_chains
            sfile = sample_file_path(m.output_base, id)
            isfile(sfile) && rm(sfile)
        end
    end

    # Remove an existing summary, `read_summary()` creates it again when needed
    rm(m.output_base * "_summary.csv"; force=true)

    # Create cmdstan data & init input files (.json or .R)
    m.data_file = String[]
    m.init_file = String[]
    m.use_json || throw(ArgumentError("R files no longer supported, use JSON instead."))
    :init in keys(kwargs) && update_json_files(m, kwargs[:init],
                                               m.num_julia_chains, "init")
    :data in keys(kwargs) && update_json_files(m, kwargs[:data],
                                               m.num_julia_chains, "data")

    m.sample_file = String[]
    m.log_file = String[]
    m.diagnostic_file = String[]
    m.cmds = [stan_cmds(m, id; kwargs...) for id in 1:m.num_julia_chains]


    if !m.show_logging
        run(pipeline(par(m.cmds), stdout=m.log_file[1]))
    else
        run(pipeline(par(m.cmds); stdout=`tee -a $(m.log_file[1])`))
    end
 end

"""

Generate a cmdstan command line (a run `cmd`).

$(SIGNATURES)

Internal, not exported.
"""
function stan_cmds(m::T, id::Int; kwargs...) where {T <: CmdStanModels}
    if m.use_cpp_chains && m.check_num_chains
        append!(m.sample_file, [m.output_base  * "_chain.csv"])
    else
        for id in 1:m.num_julia_chains
            append!(m.sample_file, [sample_file_path(m.output_base, id)])
        end
    end

    append!(m.log_file, [log_file_path(m.output_base, id)])

    if length(m.diagnostic_file) > 0
      append!(m.diagnostic_file, [diagnostic_file_path(m.output_base, id)])
    end
    
    cmdline(m, id; kwargs...)
end
