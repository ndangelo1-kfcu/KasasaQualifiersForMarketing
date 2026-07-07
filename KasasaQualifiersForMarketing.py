# FindKasasaQualifiersForMarketing
# MMayer Jan 2022
# This file will execute a stored procedure in the ARCU database and save the output to a file

# from datetime import date
import datetime
import logging
import os
import sys
from logging.handlers import TimedRotatingFileHandler


class NonRetryableJobError(Exception):
    pass


def configure_logger():
    log_name = "FindKasasaQualifiersForMarketing"
    logger = logging.getLogger(log_name)
    logger.setLevel(logging.INFO)

    formatter = logging.Formatter("%(asctime)s %(levelname)s %(name)s - %(message)s")

    script_dir = os.path.dirname(os.path.abspath(__file__))
    log_dir = os.path.join(script_dir, "logs")
    os.makedirs(log_dir, exist_ok=True)
    log_file = os.path.join(log_dir, "KasasaQualifiersForMarketing.log")

    file_handler = TimedRotatingFileHandler(
        log_file, when="D", interval=30, backupCount=3, encoding="utf-8"
    )
    file_handler.setLevel(logging.INFO)
    file_handler.setFormatter(formatter)

    console_handler = logging.StreamHandler()
    console_handler.setLevel(logging.INFO)
    console_handler.setFormatter(formatter)

    logger.handlers.clear()
    logger.addHandler(file_handler)
    logger.addHandler(console_handler)
    logger.propagate = False
    return logger, log_file


log, active_log_file = configure_logger()


def main():
    today = datetime.datetime.now()
    year = today.year
    month_name = today.strftime("%b")
    output_path = (
        r"\\kfcu\share\pr\MIS\Business Intelligence\MarketingData\KasasaQualifiers_"
        + month_name
        + "_"
        + str(year)
        + ".csv"
    )

    log.info("Job started. Log file: %s", active_log_file)
    log.info("Output path: %s", output_path)

    try:
        import pandas as pd
        import pyodbc
    except Exception as err:
        log.exception("Failed to import required modules (pandas/pyodbc): %s", err)
        raise NonRetryableJobError("Missing required Python modules.") from err

    if "ODBC Driver 17 for SQL Server" in pyodbc.drivers():
        odbc_driver = "ODBC Driver 17 for SQL Server"
    elif "ODBC Driver 13.1 for SQL Server" in pyodbc.drivers():
        odbc_driver = "ODBC Driver 13.1 for SQL Server"
    elif "ODBC Driver 13 for SQL Server" in pyodbc.drivers():
        odbc_driver = "ODBC Driver 13 for SQL Server"
    else:
        raise NonRetryableJobError(
            "Required SQL Server ODBC driver not found. "
            f"Installed drivers: {pyodbc.drivers()}"
        )

    conn = None
    try:
        conn = pyodbc.connect(
            "DRIVER={"
            + odbc_driver
            + "};SERVER=VSARCU02;DATABASE=ARCUSYM000;Trusted_Connection=yes;"
        )

        qstr = " DECLARE\t@return_value int "
        qstr = (
            qstr
            + " SET NOCOUNT ON;  EXEC\t@return_value = [cu].[KFCU_sp_GetKasasaQualifiers]  "
        )
        df = pd.read_sql_query(qstr, conn)
        df.to_csv(output_path, "w", index=False, header=False)
        log.info("Job completed. Rows exported: %s", len(df.index))
    except Exception:
        log.exception("Job failed during database query or file export.")
        raise
    finally:
        if conn is not None:
            conn.close()


if __name__ == "__main__":
    try:
        main()
    except NonRetryableJobError as err:
        log.error("Non-retryable job failure: %s", err)
        sys.exit(2)
    except Exception:
        sys.exit(1)
