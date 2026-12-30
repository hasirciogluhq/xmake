#include <stdio.h>
#include "counter.h"

int main(int argc, char** argv) {
    counter_add(2);
    printf("total %d\n", counter_add(3));
    return 0;
}
