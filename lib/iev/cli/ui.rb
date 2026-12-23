# frozen_string_literal: true

# (c) Copyright 2020 Ribose Inc.
#

module Iev
  module Cli
    # @todo
    #   Make it thread-safe.  Currently, calling UI methods from different
    #   threads may result with mangled output.  At first glance it seems like
    #   something is wrong with carriage returns, but more research is needed.
    module Ui
      module_function

      def debug(*)
        Helper.cli_out(:debug, *)
      end

      def warn(*)
        Helper.cli_out(:warn, *)
      end

      # Prints progress message which will be replaced on next call.
      def progress(message)
        return unless Helper.progress?

        print "#{Helper.clear_progress}#{message} "
      end

      # Prints generic message.
      def info(message)
        print "#{Helper.clear_progress}#{message}\n"
      end

      # Prints error message to stderr.
      def error(message)
        Kernel.warn "Error: #{message}"
      end

      # Sets an UI tag which will be prepended to messages printed with
      # #debug and #warn.
      def set_ui_tag(str)
        Thread.current[:iev_ui_tag] = str
      end

      module Helper
        module_function

        def clear_progress
          progress? ? "\r#{' ' * 40}\r" : ""
        end

        def cli_out(level, *args)
          topic = args[0].is_a?(Symbol) ? args.shift : nil
          message = args.join(" ").chomp
          ui_tag = Thread.current[:iev_ui_tag]

          return unless should_out?(level, topic)

          print [
            clear_progress,
            ui_tag,
            ui_tag && ": ",
            message,
            "\n",
          ].join
        end

        def should_out?(level, topic)
          topic.nil? || level == :warn || debug_topic?(topic)
        end

        # The CLI sets these globals on the main Ractor only; a worker
        # sees the defaults (no progress, no debug flags) instead of
        # raising on the main-owned global variables.
        def progress?
          Ractor.current == Ractor.main && $IEV_PROGRESS
        end

        def debug_topic?(topic)
          Ractor.current == Ractor.main && $IEV_DEBUG && $IEV_DEBUG[topic]
        end
      end
    end
  end
end
