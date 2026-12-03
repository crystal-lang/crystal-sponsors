require "http/client"
require "json"

module OpenCollective
  # Members that never made a payment (admins, some anonymous backers) come
  # with `"lastTransactionAt": null`. We treat that as "a long time ago".
  module LastTransactionTime
    FORMAT = Time::Format.new("%Y-%m-%d %H:%M")

    def self.from_json(pull : JSON::PullParser) : Time
      if pull.kind.null?
        pull.read_null
        Time.unix(0)
      else
        FORMAT.from_json(pull)
      end
    end
  end

  class Member
    include JSON::Serializable

    property name : String
    property type : String
    property role : String
    property isActive : Bool
    property totalAmountDonated : Float64
    property lastTransactionAmount : Float64
    property twitter : String?
    property github : String?
    property website : String?
    property image : String?

    @[JSON::Field(converter: Time::Format.new("%Y-%m-%d %H:%M"))]
    property createdAt : Time

    @[JSON::Field(converter: OpenCollective::LastTransactionTime)]
    property lastTransactionAt : Time
    
  end

  class API
    def initialize(@team : String)
      @client = HTTP::Client.new("opencollective.com", tls: true)
    end

    def members : Array(Member)
      response = @client.get("/#{@team}/members/all.json").body

      begin
        Array(Member).from_json(response)
      rescue ex : JSON::ParseException
        puts "Error trying to parse OpenCollective JSON Response from /#{@team}/members/all.json"
        puts response
        raise ex
      end
    end
  end
end