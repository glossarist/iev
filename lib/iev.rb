# frozen_string_literal: true

require "iev/version"

# plurimath and unitsml both depend on mml, which has a transitive
# dependency version mismatch with lutaml-model in some environments.
# Load them when available; the DataSource/Db APIs work without them.
begin
  require "plurimath"
rescue LoadError
  nil
end

begin
  require "unitsml"
rescue LoadError
  nil
end

module Iev
  # IEV dataset URN — single source of truth for all concept references.
  IEV_SOURCE = "urn:iec:std:iec:60050"

  autoload :BibliographyBuilder, "iev/bibliography_builder"
  autoload :Cli, "iev/cli"
  autoload :Config, "iev/config"
  autoload :Converter, "iev/converter"
  autoload :DataConversions, "iev/data_conversions"
  autoload :DataSource, "iev/data_source"
  autoload :DbWriter, "iev/db_writer"
  autoload :Exporter, "iev/exporter"
  autoload :FigureBuilder, "iev/figure_builder"
  autoload :IevCode, "iev/iev_code"
  autoload :Iso639Code, "iev/iso_639_code"
  autoload :MultiDocYaml, "iev/multi_doc_yaml"
  autoload :Profiler, "iev/profiler"
  autoload :Reconciler, "iev/reconciler"
  autoload :RelatonDb, "iev/relaton_db"
  autoload :Scraper, "iev/scraper"
  autoload :Section, "iev/section"
  autoload :SourceParser, "iev/source_parser"
  autoload :SubjectArea, "iev/subject_area"
  autoload :SubjectAreas, "iev/subject_areas"
  autoload :SubjectAreaConcepts, "iev/subject_area_concepts"
  autoload :SupersessionParser, "iev/supersession_parser"
  autoload :TableConverter, "iev/table_converter"
  autoload :TermAttrsParser, "iev/term_attrs_parser"
  autoload :TermBuilder, "iev/term_builder"
  autoload :Utilities, "iev/utilities"

  # --- Configuration ---

  CONFIG_SLOT = :__iev_config_instance__

  # @return [Config]
  def self.config
    if Ractor.current == Ractor.main
      @config ||= Config.new
    else
      Ractor.current[CONFIG_SLOT] ||= Config.new
    end
  end

  # Yield the config object for initialization.
  # @yield [Config]
  def self.configure
    yield(config) if block_given?
  end

  # Reset config (useful in tests).
  def self.reset_config!
    if Ractor.current == Ractor.main
      @config = nil
    else
      Ractor.current[CONFIG_SLOT] = nil
    end
  end

  # Publish global read-only state for worker Ractors (Context
  # architecture): global read-only content is shared as frozen
  # shareable snapshots; mutable context (Iev.config, RelatonDb,
  # MathmlToAsciimath cache) stays per-Ractor.
  #
  # Call from the main Ractor after loading the gem and before spawning
  # workers; idempotent.
  def self.publish_ractor_state!
    return unless defined?(::Ractor) &&
      ::Ractor.current == ::Ractor.main

    SubjectAreas.publish_ractor_state!
    if defined?(::Glossarist) &&
        ::Glossarist.respond_to?(:publish_ractor_state!)
      ::Glossarist.publish_ractor_state!
    end
    nil
  end

  # --- Data fetching ---

  # Fetch term designation from IEV data.
  #
  # @param [String] code for example "103-01-02"
  # @param [String] lang language code, for example "en"
  #
  # @return [String, nil] if found then term,
  #   if code or language not found then nil.
  def self.get(code, lang)
    DataSource.fetch_term_designation(code, lang)
  rescue DataSource::NotFoundError
    nil
  end

  # Fetch full concept data (all languages) for a given IEV code.
  #
  # @param [String] code IEV code, e.g. "103-01-02"
  # @return [Hash] concept data hash with all languages
  # @raise [DataSource::NotFoundError] if concept not found
  def self.fetch_concept(code)
    DataSource.fetch_concept(code)
  end

  # Fetch localized term data for a given IEV code and language.
  #
  # @param [String] code IEV code, e.g. "103-01-02"
  # @param [String] lang language code, e.g. "en" or "eng"
  # @return [Hash, nil] localized concept data or nil if not found
  # @raise [DataSource::NotFoundError] if concept not found
  def self.fetch_term(code, lang)
    DataSource.fetch_term(code, lang)
  end

  # --- Scraping ---

  # Scrape concept data from Electropedia for a given IEV code.
  # Uses Ferrum (headless Chrome) to handle AWS WAF challenge.
  #
  # @param code [String] IEV code, e.g. "103-01-02"
  # @return [Hash, nil] concept data hash or nil if not found
  def self.scrape_concept(code)
    Scraper.new.fetch_concept(code)
  end

  # --- Subject area / section queries ---

  # Return all IEV subject areas with their sections (from bundled data).
  # @return [Array<SubjectArea>]
  def self.subject_areas
    SubjectAreas.all
  end

  # Find a subject area by code.
  # @param code [String, Integer] e.g. "102"
  # @return [SubjectArea, nil]
  def self.find_subject_area(code)
    SubjectAreas.find_area(code)
  end

  # Find a section by its section code.
  # @param section_code [String] e.g. "102-01"
  # @return [Section, nil]
  def self.find_section(section_code)
    SubjectAreas.find_section(section_code)
  end

  # Return sections for a given area code.
  # @param code [String, Integer] e.g. "102"
  # @return [Array<Section>]
  def self.sections_for(code)
    SubjectAreas.sections_for(code)
  end

  # Return the parent subject area for a given section code.
  # @param section_code [String] e.g. "102-01"
  # @return [SubjectArea, nil]
  def self.area_for_section(section_code)
    SubjectAreas.area_for_section(section_code)
  end

  # Parse an IEV code into its structural components.
  # @param code [String] e.g. "103-01-02"
  # @return [IevCode, nil] nil if the code is blank
  def self.parse_code(code)
    IevCode.parse(code)
  end
end
