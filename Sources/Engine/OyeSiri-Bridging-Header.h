#ifndef OYESIRI_BRIDGING_HEADER_H
#define OYESIRI_BRIDGING_HEADER_H

#include "Exploit/bad_query.h"
#include "Exploit/mcm_bridge.h"
#include "Exploit/worse_query.h"

// Declaraciones de la cadena kernel: sólo se incluyen en la variante
// KERNEL_BUILD; la build pública no enlaza ni declara el kernel.
#if KERNEL_BUILD
#include "Kernel/kexploit_opa334.h"
#include "Kernel/sandbox_escape.h"
#include "Kernel/kutils.h"
#endif

#endif
