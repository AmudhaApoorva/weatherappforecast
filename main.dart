import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

// ⚠ Replace with your own OpenWeatherMap API key
const String apiKey = "7290796c888947b512c030dad9503dbf";

void main() {
  runApp(const WeatherApp());
}

class WeatherApp extends StatelessWidget {
  const WeatherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Advanced Weather App",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: "Roboto",
      ),
      home: const WeatherHome(),
    );
  }
}

class WeatherHome extends StatefulWidget {
  const WeatherHome({super.key});

  @override
  State<WeatherHome> createState() => _WeatherHomeState();
}

class _WeatherHomeState extends State<WeatherHome> {
  final TextEditingController _controller = TextEditingController();
  Map<String, dynamic>? currentWeather;
  List<dynamic> hourlyForecast = [];
  List<dynamic> dailyForecast = [];
  bool loading = false;

  @override
  void initState() {
    super.initState();
    fetchWeather("Delhi"); // Load default city on startup
  }

  Future<void> fetchWeather(String city) async {
    setState(() {
      loading = true;
    });

    try {
      final urlCurrent =
          "https://api.openweathermap.org/data/2.5/weather?q=$city&appid=$apiKey&units=metric";
      final urlForecast =
          "https://api.openweathermap.org/data/2.5/forecast?q=$city&appid=$apiKey&units=metric";

      final resCurrent = await http.get(Uri.parse(urlCurrent));
      final resForecast = await http.get(Uri.parse(urlForecast));

      if (resCurrent.statusCode != 200 || resForecast.statusCode != 200) {
        final msg = json.decode(resCurrent.body)["message"] ??
            "City not found or API error";
        _showError(msg);
        setState(() {
          loading = false;
        });
        return;
      }

      final dataCurrent = json.decode(resCurrent.body);
      final dataForecast = json.decode(resForecast.body);

      setState(() {
        currentWeather = dataCurrent;
        hourlyForecast = dataForecast["list"].take(8).toList(); // next 24h
        dailyForecast = _groupByDay(dataForecast["list"]);
      });
    } catch (e) {
      _showError("Failed to fetch weather data");
    } finally {
      setState(() {
        loading = false;
      });
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  List<Map<String, dynamic>> _groupByDay(List list) {
    Map<String, List> grouped = {};
    for (var item in list) {
      DateTime dt = DateTime.fromMillisecondsSinceEpoch(item["dt"] * 1000);
      String dayKey = DateFormat("yyyy-MM-dd").format(dt);
      grouped.putIfAbsent(dayKey, () => []).add(item);
    }

    List<Map<String, dynamic>> result = [];
    grouped.forEach((key, value) {
      double min = double.infinity;
      double max = -double.infinity;
      String icon = value[0]["weather"][0]["icon"];
      for (var v in value) {
        double t = (v["main"]["temp"] as num).toDouble();
        if (t < min) min = t;
        if (t > max) max = t;
      }
      result.add({
        "date": DateTime.parse(key),
        "min": min,
        "max": max,
        "icon": icon,
      });
    });
    return result.take(5).toList();
  }

  @override
  Widget build(BuildContext context) {
    final gradient = _getBackgroundGradient();

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: gradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildSearchBar(),
                const SizedBox(height: 16),
                if (loading)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (currentWeather == null)
                  const Expanded(
                    child: Center(
                      child: Text(
                        "Search for a city to see weather 🌤",
                        style: TextStyle(fontSize: 16, color: Colors.white),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _buildCurrentWeather(),
                          const SizedBox(height: 20),
                          _buildHourlyForecast(),
                          const SizedBox(height: 20),
                          _buildDailyForecast(),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            decoration: InputDecoration(
              hintText: "Enter city...",
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onSubmitted: (val) => fetchWeather(val),
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton(
          onPressed: () => fetchWeather(_controller.text),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blueAccent,
            foregroundColor: Colors.white,
          ),
          child: const Text("Go"),
        )
      ],
    );
  }

  Widget _buildCurrentWeather() {
    final w = currentWeather!;
    final temp = w["main"]["temp"].toDouble().toStringAsFixed(1);
    final desc = w["weather"][0]["description"];
    final icon = w["weather"][0]["icon"];
    final city = w["name"];

    return Column(
      children: [
        Text(city,
            style: const TextStyle(
                fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
        const SizedBox(height: 10),
        Image.network("https://openweathermap.org/img/wn/$icon@4x.png"),
        Text("$temp°C",
            style: const TextStyle(
                fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white)),
        Text(desc.toString().toUpperCase(),
            style: const TextStyle(fontSize: 18, color: Colors.white70)),
      ],
    );
  }

  Widget _buildHourlyForecast() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Hourly Forecast",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
        const SizedBox(height: 8),
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: hourlyForecast.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (ctx, i) {
              final item = hourlyForecast[i];
              final dt = DateTime.fromMillisecondsSinceEpoch(item["dt"] * 1000);
              final time = DateFormat("ha").format(dt);
              final temp = item["main"]["temp"].toDouble().toStringAsFixed(0);
              final icon = item["weather"][0]["icon"];
              return Container(
                width: 80,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(time, style: const TextStyle(color: Colors.white)),
                    Image.network("https://openweathermap.org/img/wn/$icon.png"),
                    Text("$temp°C",
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDailyForecast() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("5-Day Forecast",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
        const SizedBox(height: 8),
        Column(
          children: dailyForecast.map((day) {
            final date = DateFormat("EEE, MMM d").format(day["date"]);
            final min = day["min"].toStringAsFixed(0);
            final max = day["max"].toStringAsFixed(0);
            final icon = day["icon"];
            return Card(
              color: Colors.white24,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: Image.network("https://openweathermap.org/img/wn/$icon.png"),
                title: Text(date, style: const TextStyle(color: Colors.white)),
                trailing: Text("$min°C / $max°C",
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  LinearGradient _getBackgroundGradient() {
    if (currentWeather == null) {
      return const LinearGradient(
          colors: [Colors.blue, Colors.lightBlueAccent],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter);
    }
    final icon = currentWeather!["weather"][0]["icon"];
    if (icon.contains("d")) {
      return const LinearGradient(
          colors: [Colors.orange, Colors.deepOrangeAccent],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter);
    } else {
      return const LinearGradient(
          colors: [Colors.indigo, Colors.black87],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter);
    }
  }
}