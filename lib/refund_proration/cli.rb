require "date"
require "optparse"
require_relative "calculator"
require_relative "formatter"

class CLI
  EXIT_SUCCESS = 0
  EXIT_FAILURE = 1
  ERROR_PREFIX = "Error: "

  def self.run(argv, stdout: $stdout, stderr: $stderr, today: Date.today)
    arguments_copy = argv.dup
    options = {
      price: nil,
      date: nil,
      json: false
    }

    parser = build_option_parser(options)

    begin
      parser.parse!(arguments_copy)

      if arguments_copy.length > 0
        raise ArgumentError, "unexpected positional arguments: #{arguments_copy.join(" ")}."
      end

      if options[:price] == nil
        raise ArgumentError, "missing required --price flag."
      end

      breakdown = RefundCalculator.calculate(options[:price], options[:date], today: today)
      output = Formatter.format(breakdown, json: options[:json])
      stdout.puts(output)
      return EXIT_SUCCESS
    rescue OptionParser::ParseError, ArgumentError => error
      single_line_message = error.message.tr("\r\n", " ").strip
      stderr.puts("#{ERROR_PREFIX}#{single_line_message}")
      return EXIT_FAILURE
    end
  end

  def self.build_option_parser(options)
    parser = OptionParser.new

    parser.on("--price VALUE", String) do |value|
      options[:price] = value
    end

    parser.on("--date VALUE", String) do |value|
      options[:date] = value
    end

    parser.on("--json") do
      options[:json] = true
    end

    return parser
  end
end
