# frozen_string_literal: true

require "spec_helper"
require "open3"

# Context architecture conformance: global read-only content (the
# subject-area tables) is published by the main Ractor as a frozen
# shareable snapshot; per-Ractor context (config, caches) is created
# inside the worker itself.
#
# Every example runs in a child Ruby process so the suite process never
# spawns a Ractor (a spawned Ractor makes the remaining main-Ractor
# examples fail).
RSpec.describe "Ractor conformance" do
  def in_child_ractor(body, preamble: "")
    script = +"require \"iev\"\n"
    script << preamble
    script << "Iev.publish_ractor_state!\n"
    script << "ractor = Ractor.new do\n#{body}\nend\n"
    script << "print(RUBY_VERSION.start_with?('3.') ? " \
              "ractor.take : ractor.value)\n"

    out, err, status = Open3.capture3(RbConfig.ruby, "-Ilib", "-e", script)
    raise "#{err}#{out}" unless status.success?

    out
  end

  it "reads the published subject-area tables in a non-main Ractor" do
    result = in_child_ractor(<<~RUBY)
      area = Iev::SubjectAreas.find_area("103")
      section = Iev::SubjectAreas.find_section("103-01")
      [area.code, section.title, Iev::SubjectAreas.all.any?].inspect
    RUBY

    expect(result).to eq('["103", "General concepts", true]')
  end

  it "gives a worker its own config context" do
    result = in_child_ractor(
      <<~RUBY,
        before = Iev.config.remote_base_url
        Iev.config.remote_base_url = "https://worker.example"
        [before, Iev.config.remote_base_url].inspect
      RUBY
      preamble: "Iev.config.remote_base_url = 'https://main.example'\n",
    )

    expect(result).to eq(
      "[\"#{Iev::Config::DEFAULT_REMOTE_BASE_URL}\", " \
      "\"https://worker.example\"]",
    )
  end

  it "clears the per-Ractor mathml cache in a non-main Ractor" do
    result = in_child_ractor(<<~RUBY)
      Iev::Converter::MathmlToAsciimath.clear_cache
      :cleared.inspect
    RUBY

    expect(result).to eq(":cleared")
  end
end
