# frozen_string_literal: true

RSpec.describe Iev::Profiler do
  around do |example|
    old = $IEV_PROFILE
    $IEV_PROFILE = false
    example.run
    $IEV_PROFILE = old
  end

  it "yields the block when profiling is disabled" do
    expect { |b| described_class.measure("spec", &b) }.to yield_with_no_args
  end

  it "writes a benchmark report when profiling is enabled" do
    skip "ruby-prof not available" unless defined?(RubyProf)
    skip "ruby-prof legacy API not available" unless RubyProf.respond_to?(:profile)

    require "tmpdir"
    Dir.mktmpdir do |tmp|
      profiler = described_class.new("spec", dir: tmp)
      retval = profiler.run! { :done }
      expect(retval).to eq(:done)

      bench_report = File.join(tmp, "spec-bench.txt")
      expect(File).to exist(bench_report)
      expect(File.read(bench_report)).to match(/user\s+system/)
    end
  end
end
