/* AEGIS-OS behavioral engine — dtrace probes
 * Feed output into: aegis-behavior watch
 * Requires: loader.conf -> dtrace_load="YES" (or kldload dtraceall)
 */

/* Process execution */
proc:::exec
{
    printf("dtrace: proc:::exec pid=%d ppid=%d uid=%d comm=%s args=%s\n",
        pid, ppid, uid, execname, curpsinfo->pr_psargs);
}

/* Syscall entry for security-relevant calls (cheap allow-list) */
syscall::entry
/ execname != "" && (probefunc == "open" || probefunc == "unlink" || probefunc == "chmod" || probefunc == "rename") /
{
    printf("dtrace: syscall:::entry pid=%d uid=%d comm=%s probe=%s\n",
        pid, uid, execname, probefunc);
}

/* File I/O start */
io:::start
/ args[0] != 0 /
{
    printf("dtrace: io:::start pid=%d uid=%d comm=%s\n", pid, uid, execname);
}
