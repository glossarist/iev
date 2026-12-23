# frozen_string_literal: true

# (c) Copyright 2020 Ribose Inc.
#

module Iev
  # @todo This needs to be rewritten.
  class Iso639Code
    COUNTRY_CODES = Ractor.make_shareable(
      YAML.safe_load_file(
        File.join(__dir__, "iso_639_2.yaml"),
        permitted_classes: [Symbol],
      ),
    )
    # rubocop:disable-next Style/MutableConstant
    THREE_CHAR_MEMO = {} # Memoization cache, must be mutable

    MEMO_SLOT = :__iev_iso639_three_char_memo__

    def initialize(two_char_code)
      @code = case two_char_code.length
              when 2
                two_char_code
              else
                # This is to handle code "nl BE" in the Iev sheet
                two_char_code.split.first
              end
    end

    def find(code_type)
      code = country_codes.detect do |key, value|
        key if value["iso_639_1"] == @code.to_s && value[code_type]
      end

      raise StandardError, "Iso639Code not found for '#{@code}'!" if code.nil?

      code
    end

    def self.three_char_code(two_char_code, code_type = "terminology")
      memo_index = [two_char_code, code_type]
      memo = if Ractor.current == Ractor.main
               THREE_CHAR_MEMO
             else
               Ractor.current[MEMO_SLOT] ||= {}
             end
      memo[memo_index] ||= new(two_char_code).find(code_type)
    end

    private

    def country_codes
      COUNTRY_CODES
    end
  end
end
