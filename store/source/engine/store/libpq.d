/// The few functions of PostgreSQL's own C library that we call. PostgreSQL 16, documentation chapter 34.
module engine.store.libpq;

package extern (C) nothrow @nogc @system
{
    struct PGconn;
    struct PGresult;

    PGconn* PQconnectdbParams(const(char*)* keywords, const(char*)* values, int expandDatabaseName);
    void PQfinish(PGconn* link);
    int PQstatus(const PGconn* link);
    char* PQerrorMessage(const PGconn* link);
    int PQbackendPID(const PGconn* link);

    PGresult* PQexec(PGconn* link, const char* sql);
    PGresult* PQexecParams(PGconn* link, const char* sql, int count, const uint* types, const(char*)* values, const int* lengths,
        const int* formats, int resultFormat);
    void PQclear(PGresult* result);
    int PQresultStatus(const PGresult* result);
    char* PQresultErrorMessage(const PGresult* result);
    char* PQresultErrorField(const PGresult* result, int field);
    char* PQcmdStatus(PGresult* result);
    char* PQcmdTuples(PGresult* result);
    int PQntuples(const PGresult* result);
    int PQnfields(const PGresult* result);
    int PQgetisnull(const PGresult* result, int row, int column);
    int PQgetlength(const PGresult* result, int row, int column);
    char* PQgetvalue(const PGresult* result, int row, int column);
}

package enum connectionOk = 0;                      // ConnStatusType
package enum emptyQuery = 0, commandOk = 1, tuplesOk = 2;     // ExecStatusType
package enum sqlState = 'C';                        // PG_DIAG_SQLSTATE
