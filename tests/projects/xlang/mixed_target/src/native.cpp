#include <stdexcept>
#include <vector>
#include "mixed_target.h"

extern "C" int native_sum(int count) {
    std::vector<int> values;
    for (int i = 1; i <= count; i++) {
        values.push_back(square(i));
    }
    int sum = 0;
    for (int value : values) {
        sum += value;
    }
    return sum;
}

extern "C" int native_catch(int value) {
    try {
        throw std::runtime_error("native");
    } catch (const std::exception&) {
        return value + 1;
    }
}
