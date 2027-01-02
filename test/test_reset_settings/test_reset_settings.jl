using StanSample, InferenceObjects, Test

# Settings passed to stan_sample() apply to that call only (issue #82).

stan = "
parameters {
  vector[2] x;
}
model {
  x ~ std_normal();
}
";

sm = SampleModel("reset", stan)

settings(m) = NamedTuple(f => getfield(m, f) for f in keys(StanSample.SAMPLE_DEFAULTS))
args(m) = m.cmds[1].exec[2:end]
csv_rows(m) = count(l -> !startswith(l, "#"), eachline(m.sample_file[1])) - 1
draws(m) = read_samples(m, :array)

# All draws in the .csv file are read, no rows are left at zero
function check_draws(m, n)
    a = draws(m)
    @test csv_rows(m) == n
    @test size(a) == (n, 2, m.num_chains)
    @test !any(all(iszero, a[i, :, c]) for i in axes(a, 1), c in axes(a, 3))
end

@testset "New model has the defaults" begin
    @test settings(sm) == StanSample.SAMPLE_DEFAULTS
end

stan_sample(sm)
default_args = args(sm)

@testset "Second call is not affected by $(keys(kw))" for (kw, n) in [
    ((num_samples=2000,), 2000),
    ((num_samples=500,), 500),
    ((num_warmups=500, save_warmup=true), 1500),
    ((thin=2,), 500),
    ((thin=3, save_warmup=true), 668),
    ((num_chains=2, engaged=false), 1000),
    ((engine=:static, int_time=1.0), 1000),
    ((delta=0.9, seed=123, sig_figs=10, metric=:dense_e, stepsize=0.5,
        max_depth=8), 1000),
]
    exec_time = mtime(sm.exec_path)
    @test success(stan_sample(sm; kw...))
    check_draws(sm, n)
    @test all(getfield(sm, k) == v for (k, v) in pairs(kw))

    @test success(stan_sample(sm))
    check_draws(sm, 1000)
    @test settings(sm) == StanSample.SAMPLE_DEFAULTS
    @test args(sm) == default_args
    @test length(sm.cmds) == 4
    @test mtime(sm.exec_path) == exec_time
end

@testset "C++ chains are not remembered" begin
    stan_sample(sm; use_cpp_chains=true, num_chains=2)
    @test sm.num_julia_chains == 1
    stan_sample(sm)
    @test settings(sm) == StanSample.SAMPLE_DEFAULTS
    @test args(sm) == default_args
end

@testset "Assigned settings are reset" begin
    sm.num_samples = 500
    stan_sample(sm)
    check_draws(sm, 1000)
end

@testset "Keywords reach cmdstan" begin
    stan_sample(sm; thin=4)
    @test "thin=4" in args(sm)

    stan_sample(sm; max_depth=5)
    @test "engine=nuts" in args(sm)
    @test "max_depth=5" in args(sm)

    stan_sample(sm; engine=:static, int_time=1.5)
    @test "engine=static" in args(sm)
    @test "int_time=1.5" in args(sm)

    @test_logs (:warn, r"int_time") match_mode=:any stan_sample(sm; int_time=1.5)
    @test_logs (:warn, r"max_depth") match_mode=:any stan_sample(sm;
        engine=:static, max_depth=5)

    stan_sample(sm; init_bound=1)
    @test "init=1" in args(sm)

    # An init file takes precedence over init_bound
    stan_sample(sm; init=Dict("x" => [0.1, 0.2]), init_bound=1)
    @test !("init=1" in args(sm))
    @test any(endswith("_init_1.json"), args(sm))
end

@testset "inferencedata with thinned warmup" begin
    stan_sample(sm; thin=3, save_warmup=true, num_warmups=500)
    idata = inferencedata(sm)
    @test size(idata.posterior.x) == (334, 4, 2)
    @test size(idata.warmup_posterior.x) == (167, 4, 2)
end

@testset "Summary belongs to the latest call" begin
    sm2 = SampleModel("summary", "
        data { real mu; }
        parameters { real y; }
        model { y ~ normal(mu, 1); }
    ")
    for mu in (0.0, 100.0)
        stan_sample(sm2; data=Dict("mu" => mu))
        sdf = read_summary(sm2)
        @test only(sdf[sdf.parameters .== :y, :mean]) ≈ mu atol=1
        @test only(describe(sm2, [:y]).mean) ≈ mu atol=1
    end
end
