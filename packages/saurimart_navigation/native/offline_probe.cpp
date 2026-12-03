#include <boost/property_tree/json_parser.hpp>
#include <valhalla/tyr/actor.h>
#include <algorithm>
#include <chrono>
#include <fstream>
#include <iostream>
#include <sstream>
#include <vector>

// Run on the target CPU with the graph installed locally. Output contains
// timings only. Supply a route and a second request starting off that route.
int main(int argc, char** argv) {
  if (argc != 4) {
    std::cerr << "usage: offline_probe config.json route.json reroute.json\n";
    return 2;
  }
  using Clock = std::chrono::steady_clock;
  try {
    boost::property_tree::ptree config;
    boost::property_tree::read_json(argv[1], config);
    if (!config.get<std::string>("mjolnir.tile_url", "").empty())
      throw std::runtime_error("remote tile loading enabled");
    valhalla::tyr::actor_t actor(config, true);
    for (int request = 2; request < 4; ++request) {
      std::ifstream file(argv[request]);
      if (!file) throw std::runtime_error("missing request");
      std::ostringstream input;
      input << file.rdbuf();
      std::vector<double> samples;
      for (int run = 0; run <= 20; ++run) {
        auto begin = Clock::now();
        const auto response = actor.route(input.str());
        double ms = std::chrono::duration<double, std::milli>(Clock::now()-begin).count();
        boost::property_tree::ptree parsed;
        std::istringstream json(response);
        boost::property_tree::read_json(json,parsed);
        if (parsed.get<int>("trip.status") != 0 ||
            parsed.get<double>("trip.summary.length") <= 0 ||
            parsed.get_child("trip.legs").empty())
          throw std::runtime_error("no navigable road route");
        if (run == 0) std::cout << "first_ms=" << ms << '\n';
        else samples.push_back(ms);
      }
      std::sort(samples.begin(),samples.end());
      std::cout << (request == 2 ? "route" : "reroute") << "_warm_p95_ms=" << samples[18] << '\n';
    }
    return 0;
  } catch (const std::exception&) {
    std::cerr << "Local graph, request or routing failure\n";
    return 1;
  }
}

