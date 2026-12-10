require "http/client"
require "log"

# Downloads the logos of the sponsors into _data/logos/. 
# On website logos are stored at assets/sponsors/, so the CSVs 
# refer to the logos by the website path

module Logos
  DIR         = "_data/logos"
  PATH_PREFIX = "sponsors"
  MAX_BYTES   = 1_000_000

  EXTENSIONS = {
    "image/jpeg"    => "jpg",
    "image/png"     => "png",
    "image/svg+xml" => "svg",
    "image/webp"    => "webp",
  }

  # Returns the path the website uses.
  # Blank logos and logos that are not a URL are returned unchanged.
  def self.resolve(name : String, logo : String?) : String?
    return logo unless logo && logo.starts_with?(%r{https?://})

    slug = name.downcase.gsub(/\W/, "_")

    if existing = Dir.glob("#{DIR}/#{slug}.*").first?
      return "#{PATH_PREFIX}/#{File.basename(existing)}"
    end

    filename = nil
    HTTP::Client.get(logo) do |response|
      raise "Downloading the logo of '#{name}' (#{logo}) failed with HTTP #{response.status_code}" unless response.success?

      extension = EXTENSIONS[response.content_type]? ||
                  raise "The logo of '#{name}' (#{logo}) has an unsupported type: #{response.content_type.inspect}"

      data = IO::Memory.new
      IO.copy(response.body_io, data, MAX_BYTES + 1)
      raise "The logo of '#{name}' (#{logo}) is larger than #{MAX_BYTES} bytes" if data.size > MAX_BYTES

      Dir.mkdir_p(DIR)
      filename = "#{slug}.#{extension}"
      File.write(File.join(DIR, filename), data.to_slice)
      Log.info { "Downloaded the logo of '#{name}' as #{filename}" }
    end

    "#{PATH_PREFIX}/#{filename}"
  end
end