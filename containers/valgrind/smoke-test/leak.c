/* The smoke test's client (smoke-test.sh): one error of each kind that
 * memcheck's summary names. Compiled without optimization, so that the
 * compiler keeps the read and the leak. */
#include <stdlib.h>

int main(void)
{
    char *leaked = malloc(16);
    char *block = malloc(8);
    volatile char past_the_end = block[8];

    free(block);
    (void)leaked;
    (void)past_the_end;
    return 0;
}
