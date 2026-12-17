######### Stan program example  ###########

using MCMCChains, Statistics
using StanSample
#using StatsPlots

bernoullimodel = "
data { 
  int<lower=1> N; 
  array[N] int y;
} 
parameters {
  real<lower=0,upper=1> theta;
} 
model {
  theta ~ beta(1,1);
  y ~ bernoulli(theta);
}
";

observed_data = Dict("N" => 10, "y" => [0, 1, 0, 1, 0, 0, 0, 0, 0, 1])

# Default for tmpdir is to create a new tmpdir location
# To prevent recompilation of a Stan progam, choose a fixed location,
tmpdir=mktempdir()

sm = SampleModel("bernoulli", bernoullimodel, tmpdir);

rc = stan_sample(sm, data=observed_data);

if success(rc)
  chns = read_samples(sm, :mcmcchains)
  @test chns isa MCMCChains.Chains
  @test names(chns, :parameters) == [:theta]
  @test isempty(names(chns, :internals))
  chns_int = read_samples(sm, :mcmcchains; include_internals=true)
  @test :lp__ in names(chns_int, :internals)
  @test size(chns, 1) == 1000 && size(chns, 3) == 4
  @test 0.1 < mean(chns[:theta]) < 0.5
  
  # Describe the results
  chns |> display
  
  # Optionally, read samples as a a DataFrame
  df=read_samples(sm, :dataframe)
  first(df, 5)
  
  df = read_summary(sm)
  df[df.parameters .== :theta, [:mean, :ess_bulk]]
end
