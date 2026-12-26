// Read six RGBA64LE faces per frame. The square includes a guard band so
// screen-space effects, depth gathers and glow have neighbours at the join.
// Project in 16-bit RGB before the single downsample and chroma conversion.
#include <algorithm>
#include <array>
#include <bit>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <numbers>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>
#include <cstdint>
#ifdef _WIN32
#include <fcntl.h>
#include <io.h>
#endif

namespace {
using Pixel = std::array<uint16_t, 4>;
using Color = std::array<float, 4>;
static_assert(sizeof(Pixel) == 8 && std::endian::native == std::endian::little);
constexpr int steps = 4096;
using Kernels = std::array<Color, steps + 1>;
Kernels weights() {
    Kernels table;
    for (int i = 0; i <= steps; i++) {
        float a = float(i) / steps, b = 1 - a;
        table[i] = {-.5f * a * b * b, 1 - a * a * (2.5f - 1.5f * a), 1 - b * b * (2.5f - 1.5f * b),
                    -.5f * b * a * a};
    }
    return table;
}
const auto table = weights();

struct Lookup {
    uint32_t begin;
    uint16_t dx, dy;
    Color read(const Pixel* data, int stride) const {
        const auto& x = table[dx];
        const auto& y = table[dy];
        Color c{};
        for (int j = 0; j < 4; j++) {
            auto row = data + begin + stride * j;
            for (int ch = 0; ch < 3; ch++) {
                c[ch] +=
                    y[j] * (x[0] * row[0][ch] + x[1] * row[1][ch] + x[2] * row[2][ch] + x[3] * row[3][ch]);
            }
        }
        return c;
    }
};
struct Join {
    int x;
    float fraction;
    Lookup other;
};
struct Row {
    std::vector<Lookup> primary;
    std::vector<Join> adjacent;
};
struct Ray {
    double x, y, z;
};
struct Projection {
    int face, width;
    std::vector<Row> rows;
    Projection(int f, int border, int w) : face(f), width(w), rows(w / 2) {
        const double focal = .5 * f - border;
        const double extra = (border - 2.5) / focal;
        auto lookup = [&](int k, double u, double v) {
            const double sx = focal * u + (f - 1) * .5, sy = focal * v + (f - 1) * .5;
            int a = int(sx), b = int(sy);
            if (a < 1 || b < 1 || a > f - 3 || b > f - 3)
                throw std::logic_error("Insufficient cube padding");
            return Lookup{uint32_t(((k * f + b - 1) * f + a - 1)), uint16_t((sx - a) * steps + .5),
                          uint16_t((sy - b) * steps + .5)};
        };
        constexpr auto pi = std::numbers::pi_v<double>;
        std::vector<double> east(w), front(w);
        for (int i = 0; i < w; i++) {
            double lambda = 2 * pi * ((i + .5) / w - .5);
            east[i] = std::sin(lambda);
            front[i] = std::cos(lambda);
        }
        for (int j = 0; j < w / 2; j++) {
            auto& row = rows[j];
            row.primary.reserve(w);
            double phi = pi * (.5 - (j + .5) / (w / 2));
            double y = std::sin(phi), r = std::cos(phi);
            for (int i = 0; i < w; i++) {
                double x = r * east[i], z = r * front[i];
                // Local horizontal, image down and depth in rludfb order.
                Ray p[6] = {{-z, -y, x}, {z, -y, -x}, {x, z, y}, {x, -z, -y}, {x, -y, z}, {-x, -y, -z}};
                int best = 0;
                for (int k = 1; k < 6; k++)
                    if (p[k].z > p[best].z) best = k;
                auto a = p[best];
                row.primary.push_back(lookup(best, a.x / a.z, a.y / a.z));
                // Weight by angular proximity, including all three cameras
                // at a corner. Each added tap keeps the sum normalized.
                double total = 1;
                for (int k = 0; k < 6; k++) {
                    auto b = p[k];
                    if (k == best || b.z * (1 + extra) <= a.z) continue;
                    double t = 1 - (a.z / b.z - 1) / extra;
                    double weight = t * t * (3 - 2 * t);
                    total += weight;
                    row.adjacent.push_back({i, float(weight / total), lookup(k, b.x / b.z, b.y / b.z)});
                }
            }
        }
    }
    void project(const Pixel* data, Pixel* output, int workers) const {
        std::vector<std::jthread> threads;
        threads.reserve(workers);
        for (int n = 0; n < workers; n++)
            threads.emplace_back([=, this] {
                std::vector<Color> scan(width);
                for (int j = n; j < width / 2; j += workers) {
                    const auto& row = rows[j];
                    for (int i = 0; i < width; i++)
                        scan[i] = row.primary[i].read(data, face);
                    for (const auto& join : row.adjacent) {
                        Color b = join.other.read(data, face);
                        auto& a = scan[join.x];
                        for (int m = 0; m < 3; m++)
                            a[m] += join.fraction * (b[m] - a[m]);
                    }
                    for (int i = 0; i < width; i++) {
                        Pixel& out = output[j * width + i];
                        for (int m = 0; m < 3; m++)
                            out[m] = uint16_t(std::clamp(scan[i][m] + .5f, 0.f, 65535.f));
                        out[3] = 65535;
                    }
                }
            });
    }
};
} // namespace

int main(int argc, char** argv) try {
#ifdef _WIN32
    _setmode(_fileno(stdin), _O_BINARY);
    _setmode(_fileno(stdout), _O_BINARY);
#endif
    if (argc != 6) throw std::invalid_argument("usage: windfilm-stitch face border width frames threads");
    int f = std::stoi(argv[1]), border = std::stoi(argv[2]), w = std::stoi(argv[3]);
    int frames = std::stoi(argv[4]), workers = std::stoi(argv[5]);
    if (f < 64 || f > 4096 || border < 4 || border > f / 4 || w < 128 || w > 8192 || w % 2 ||
        frames <= 0 || workers <= 0 || workers > 64)
        throw std::invalid_argument("Invalid projection parameters");
    const Projection projection(f, border, w);
    std::vector<Pixel> input(6 * f * f), output(w * (w / 2));
    for (int i = 0; i < frames; i++) {
        if (std::fread(input.data(), sizeof(Pixel), input.size(), stdin) != input.size())
            throw std::runtime_error("Incomplete spherical frame " + std::to_string(i));
        projection.project(input.data(), output.data(), workers);
        if (std::fwrite(output.data(), sizeof(Pixel), output.size(), stdout) != output.size())
            throw std::runtime_error("Incomplete output");
    }
    if (std::fgetc(stdin) != EOF || std::ferror(stdin))
        throw std::runtime_error("Unexpected cube stream length");
    if (std::fflush(stdout)) throw std::runtime_error("Flush failed");
    return 0;
} catch (const std::exception& e) {
    std::fprintf(stderr, "%s\n", e.what());
    return 1;
}
