# frozen_string_literal: true

require "moxml"

module Iev
  module Converter
    class MathmlToAsciimath
      using DataConversions

      GREEK_ENTITIES = {
        "&alpha;" => "alpha",
        "&beta;" => "beta",
        "&gamma;" => "gamma",
        "&Gamma;" => "Gamma",
        "&delta;" => "delta",
        "&Delta;" => "Delta",
        "&epsilon;" => "epsilon",
        "&varepsilon;" => "varepsilon",
        "&zeta;" => "zeta",
        "&eta;" => "eta",
        "&theta;" => "theta",
        "&Theta;" => "Theta",
        "&vartheta;" => "vartheta",
        "&iota;" => "iota",
        "&kappa;" => "kappa",
        "&lambda;" => "lambda",
        "&Lambda;" => "Lambda",
        "&mu;" => "mu",
        "&nu;" => "nu",
        "&xi;" => "xi",
        "&Xi;" => "Xi",
        "&pi;" => "pi",
        "&Pi;" => "Pi",
        "&rho;" => "rho",
        "&sigma;" => "sigma",
        "&Sigma;" => "Sigma",
        "&tau;" => "tau",
        "&upsilon;" => "upsilon",
        "&phi;" => "phi",
        "&Phi;" => "Phi",
        "&varphi;" => "varphi",
        "&chi;" => "chi",
        "&psi;" => "psi",
        "&Psi;" => "Psi",
        "&omega;" => "omega",
      }.freeze

      MATH_CACHE_SLOT = :__iev_mathml_asciimath_cache__

      class << self
        def convert(input)
          mathml_to_asciimath(input)
        end

        # Clear the Plurimath expression cache. Call between export runs.
        def clear_cache
          if Ractor.current == Ractor.main
            @math_cache = nil
          else
            Ractor.current[MATH_CACHE_SLOT] = nil
          end
        end

        private

        # Parse an HTML fragment into its body element (moxml).
        def html_body(input)
          Moxml.new.parse_html(input).at_css("body")
        end

        # Per-Ractor cache: mutable context, never shared.
        def math_cache
          if Ractor.current == Ractor.main
            @math_cache ||= {}
          else
            Ractor.current[MATH_CACHE_SLOT] ||= {}
          end
        end

        # Plurimath is a soft dependency (lib/iev.rb loads it when the
        # bundle resolves it; the gemspec declares it but a transitive
        # mml/lutaml-model version clash can drop it). The conversion
        # degrades to no-op there, matching the documented contract -
        # and the guard is checked INSIDE the cached block so an
        # environment where the gem appears later still picks it up.
        def mathml_to_asciimath_cached(math_xml)
          unless defined?(Plurimath::Math)
            begin
              require "plurimath"
            rescue LoadError
              return ""
            end
          end
          Plurimath::Math.parse(math_xml, :mathml).to_asciimath.strip
        rescue Plurimath::Math::ParseError
          ""
        end

        def mathml_to_asciimath(input)
          return input unless input&.match?(/<|&/)

          return html_to_asciimath(input) unless input.include?("<math>")

          to_asciimath = html_body(input)

          to_asciimath.xpath(".//*[local-name()='math']").each do |math_element|
            math_xml = math_element.to_xml
            asciimath = math_cache[math_xml] ||= mathml_to_asciimath_cached(math_xml)

            if asciimath.empty?
              math_element.remove
            else
              math_element.replace "stem:[#{asciimath}]"
            end
          end

          html_to_asciimath(
            to_asciimath.inner_xml,
          )
        end

        def html_to_asciimath(input)
          return input if input.nil? || input.empty?

          # Fast path: if no HTML elements remain that need HTML parsing
          # (after parse_anchor_tag handles <i>/<sub>/<sup>/<ol>/<ul>/<font>),
          # just do the Greek entity replacement.
          unless input.match?(/<([iI]|sub|sup|ol|ul|font)\b/)
            return html_entities_to_stem(input)
          end

          to_asciimath = html_body(input)

          to_asciimath.css("i").each do |math_element|
            decoded = text_to_asciimath(math_element.text)
            case decoded.length
            when 1..12
              math_element.replace "stem:[#{decoded}]"
            when 0
              math_element.remove
            else
              math_element.replace "_#{decoded}_"
            end
          end

          to_asciimath.css("sub").each do |math_element|
            case math_element.text.length
            when 0
              math_element.remove
            else
              math_element.replace "~#{text_to_asciimath(math_element.text)}~"
            end
          end

          to_asciimath.css("sup").each do |math_element|
            case math_element.text.length
            when 0
              math_element.remove
            else
              math_element.replace "^#{text_to_asciimath(math_element.text)}^"
            end
          end

          to_asciimath.css("ol").each do |element|
            element.css("li").each do |li|
              li.replace ". #{li.text}"
            end
          end

          to_asciimath.css("ul").each do |element|
            element.css("li").each do |li|
              li.replace "* #{li.text}"
            end
          end

          to_asciimath.css('font[style*="sans-serif"]').each do |x|
            x.replace "`#{x.text}`"
          end

          html_entities_to_stem(
            to_asciimath
              .children.to_s
              .gsub("]stem:[", "")
              .gsub(%r{</?[uo]l>}, ""),
          )
        end

        def text_to_asciimath(text)
          html_entities_to_asciimath(text.decode_html)
        end

        def html_entities_to_asciimath(input)
          GREEK_ENTITIES.reduce(input) do |str, (entity, name)|
            str.gsub(entity, name)
          end
        end

        def html_entities_to_stem(input)
          GREEK_ENTITIES.reduce(input) do |str, (entity, name)|
            str.gsub(entity, "stem:[#{name}]")
          end
        end
      end
    end
  end
end
