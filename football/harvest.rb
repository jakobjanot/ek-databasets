#!/usr/bin/env ruby

require 'net/http'
require 'json'
require 'csv'
require 'openssl'

module SetDefaultOpenSSLTrustStore
  def initialize(*args, **kwargs)
    super

    cert_store = OpenSSL::X509::Store.new
    cert_store.set_default_paths
    @cert_store = cert_store
  end
end

Net::HTTP.prepend SetDefaultOpenSSLTrustStore

# Harvest football-data API
class Harvest
    API_URL = 'https://api.football-data.org/v4/'
    def initialize(api_key)
        @api_key = api_key
    end
    
    def matches(competition_id)
        url = "competitions/#{competition_id}/matches"
        request(url)
    end
    
    private
    
    def request(endpoint)
        uri = URI("#{API_URL}#{endpoint}")
        req = Net::HTTP::Get.new(uri)
        req['X-Auth-Token'] = @api_key
    
        res = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) do |http|
            http.request(req)
        end
    
        case res
        when Net::HTTPSuccess then JSON.parse(res.body)
        else
            puts "Error #{res.code}: #{res.message}"
            puts "Response body: #{res.body}"
            puts "Endpoint: #{uri}"
            res.error!
        end
    end
end

harvester = Harvest.new('d5fa8cec5a1140c5b7fdd749ba08601a')
competitions = {
    "PL" => "Premier League",
    "PD" => "La Liga",
    "SA" => "Serie A",
    "BL1" => "Bundesliga",
    "DED" => "Eredivisie"
}


competitions.each do |comp_id, comp_name|
    snake_case_name = comp_name.downcase.gsub(" ", "_")
    CSV.open("#{snake_case_name}.csv", "w") do |csv|
        csv << ["date", "home-team", "away-team", "home-score", "away-score", "status"]
        
            begin
                matches = harvester.matches(comp_id)
                matches['matches'].each do |match|
                date = match['utcDate']
                home_team = match['homeTeam']['name']
                away_team = match['awayTeam']['name']
                home_score = match['score']['fullTime']['home']
                away_score = match['score']['fullTime']['away']
                status = match['status']
                csv << [date, home_team, away_team, home_score, away_score, status]
            
            rescue Net::HTTPClientException => e
                puts "⚠️  Skipping #{comp_name} #{season}: #{e.message}"
            end
        end
    end
end