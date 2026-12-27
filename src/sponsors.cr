require "json"

record Sponsor, name : String, url : String?, logo : String?, last_payment : Float64, all_time : Float64, currency : String?, since : Time, overrides : String?, time_last_payment : Time? do
  include JSON::Serializable

  property name : String
  property url : String?
  property logo : String?
  property last_payment : Float64
  property all_time : Float64
  property currency : String?
  @[JSON::Field(converter: Time::Format.new("%b %-d, %Y"))]
  property since : Time
  property overrides : String?
  @[JSON::Field(converter: Time::Format.new("%b %-d, %Y"))]
  property time_last_payment : Time?
  property? listed : Bool = true

  def id : UInt64
    self.class.id(name, url)
  end

  def self.id(name : String, url : String?)
    name.hash ^ (url || "").hash
  end

  # Merge this sponsor with the given sponsor. Requires that the name is the same
  def merge(other : Sponsor) : Sponsor
    raise "Can't merge #{self} with #{other}" if name != other.name

    url = merge_url other
    last_payment, time_last_payment = merge_last_payment other
    copy_with(
      url: url,
      last_payment: last_payment,
      time_last_payment: time_last_payment,
      all_time: (all_time - other.all_time).abs < Float64::EPSILON ? all_time : all_time + other.all_time,
      since: Math.min(since, other.since),
    )
  end

  # If any is nil, then the other is used. Otherwise, the most recent one is used.
  def merge_url(other : Sponsor) : String?
    return url if other.url.nil?
    return other.url if url.nil? || since < other.since
    url
  end

  # Returns the last payment and its time
  def merge_last_payment(other : Sponsor) : {Float64, Time?}
    return {last_payment, time_last_payment} if other.time_last_payment.nil?
    return {other.last_payment, other.time_last_payment} if time_last_payment.nil? || time_last_payment.not_nil! < other.time_last_payment.not_nil!
    {last_payment, time_last_payment}
  end

  def update_all_time!(now)
    return self if overrides || last_payment.zero?
    time_last_payment = self.time_last_payment || return self

    months_since_last_payment = (now.year - time_last_payment.year) * 12 + now.month - time_last_payment.month
    return self unless months_since_last_payment > 0

    self.time_last_payment = now
    self.all_time += (months_since_last_payment * last_payment)
    self
  end

  def to_json(builder : JSON::Builder)
    builder.object do
      builder.field "overrides", overrides if overrides
      builder.field "name", name
      builder.field "url", url if url
      builder.field "logo", logo if logo
      builder.field "last_payment", last_payment.to_i
      if time_last_payment = self.time_last_payment
        builder.field "time_last_payment", time_last_payment.to_s("%b %-d, %Y")
      end
      builder.field "all_time", all_time.to_i
      builder.field "currency", currency if currency
      if since = self.since
        builder.field "since", since.to_s("%b %-d, %Y")
      end
      builder.field "listed", listed? unless listed?
    end
  end
end

class SponsorsBuilder
  SHOW_LOGO_FROM = 75
  SHOW_URL_FROM  =  5

  def initialize
    @sponsors = [] of Sponsor
  end

  def add(sponsor : Sponsor)
    if index = @sponsors.index { |s| s.name == sponsor.name }
      prev_sponsor = @sponsors[index]
      # We merge them if any of the two doesn't have url, or the url is the same
      sponsor = sponsor.merge prev_sponsor
      @sponsors.delete_at index
      Log.warn { "WARNING: Duplicate sponsor with name #{sponsor.name}." }
    end

    sponsor.logo = logo_for(sponsor)
    sponsor.url = nil if sponsor.last_payment < SHOW_URL_FROM
    @sponsors << sponsor
  end

  def save(io : IO)
    @sponsors.sort_by!(&.since).reverse!

    JSON.build(io, indent: 2) do |json|
      @sponsors.to_json(json)
    end
  end

  # Logos are only published for sponsors paying at least SHOW_LOGO_FROM.
  # main_export.cr downloads them.
  private def logo_for(sponsor)
    return nil if sponsor.last_payment < SHOW_LOGO_FROM
    sponsor.logo
  end
end