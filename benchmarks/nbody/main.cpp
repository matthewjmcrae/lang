// Five-body planetary simulation. BENCH_SIZE (the step count) comes from the generated
// bench_size.h.
#include <array>
#include <cmath>
#include <iostream>

#include "bench_size.h"

namespace {

constexpr double kPi = 3.141592653589793;
constexpr double kSolarMass = 4.0 * kPi * kPi;
constexpr double kDaysPerYear = 365.24;

struct Body {
  double x, y, z, vx, vy, vz, mass;
};

Body make_body(double x, double y, double z, double vx, double vy, double vz, double mass) {
  return Body{x, y, z, vx * kDaysPerYear, vy * kDaysPerYear, vz * kDaysPerYear,
              mass * kSolarMass};
}

template <std::size_t N>
void offset_momentum(std::array<Body, N>& bodies) {
  double px = 0.0, py = 0.0, pz = 0.0;
  for (const Body& b : bodies) {
    px = px + b.vx * b.mass;
    py = py + b.vy * b.mass;
    pz = pz + b.vz * b.mass;
  }
  bodies[0].vx = -px / kSolarMass;
  bodies[0].vy = -py / kSolarMass;
  bodies[0].vz = -pz / kSolarMass;
}

template <std::size_t N>
double energy(const std::array<Body, N>& bodies) {
  double e = 0.0;
  for (std::size_t i = 0; i < N; ++i) {
    const Body& a = bodies[i];
    e = e + 0.5 * a.mass * (a.vx * a.vx + a.vy * a.vy + a.vz * a.vz);
    for (std::size_t j = i + 1; j < N; ++j) {
      const Body& b = bodies[j];
      const double dx = a.x - b.x;
      const double dy = a.y - b.y;
      const double dz = a.z - b.z;
      e = e - (a.mass * b.mass) / std::sqrt(dx * dx + dy * dy + dz * dz);
    }
  }
  return e;
}

template <std::size_t N>
void advance(std::array<Body, N>& bodies, double dt) {
  for (std::size_t i = 0; i < N; ++i) {
    Body& a = bodies[i];
    for (std::size_t j = i + 1; j < N; ++j) {
      Body& b = bodies[j];
      const double dx = a.x - b.x;
      const double dy = a.y - b.y;
      const double dz = a.z - b.z;
      const double d2 = dx * dx + dy * dy + dz * dz;
      const double mag = dt / (d2 * std::sqrt(d2));
      a.vx = a.vx - dx * b.mass * mag;
      a.vy = a.vy - dy * b.mass * mag;
      a.vz = a.vz - dz * b.mass * mag;
      b.vx = b.vx + dx * a.mass * mag;
      b.vy = b.vy + dy * a.mass * mag;
      b.vz = b.vz + dz * a.mass * mag;
    }
  }
  for (Body& b : bodies) {
    b.x = b.x + dt * b.vx;
    b.y = b.y + dt * b.vy;
    b.z = b.z + dt * b.vz;
  }
}

}  // namespace

int main() {
  std::array<Body, 5> bodies{
      make_body(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0),  // Sun
      make_body(4.84143144246472090, -1.16032004402742839, -0.103622044471123109,
                0.00166007664274403694, 0.00769901118419740425, -0.0000690460016972063023,
                0.000954791938424326609),  // Jupiter
      make_body(8.34336671824457987, 4.12479856412430479, -0.403523417114321381,
                -0.00276742510726862411, 0.00499852801234917238, 0.0000230417297573763929,
                0.000285885980666130812),  // Saturn
      make_body(12.8943695621391310, -15.1111514016986312, -0.223307578892655734,
                0.00296460137564761618, 0.00237847173959480950, -0.0000296589568540237556,
                0.0000436624404335156298),  // Uranus
      make_body(15.3796971148509165, -25.9193146099879641, 0.179258772950371181,
                0.00268067772490389322, 0.00162824170038242295, -0.0000951592254519715870,
                0.0000515138902046611451),  // Neptune
  };

  offset_momentum(bodies);
  std::cout << static_cast<int>(energy(bodies) * 1000000000.0) << '\n';
  for (int s = 0; s < BENCH_SIZE; ++s) {
    advance(bodies, 0.01);
  }
  std::cout << static_cast<int>(energy(bodies) * 1000000000.0) << '\n';
  return 0;
}
