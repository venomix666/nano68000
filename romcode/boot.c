#include <stdint.h>
#include "io.h"

extern void monitor_run(void);

void start(void)
{
    monitor_run();
}

