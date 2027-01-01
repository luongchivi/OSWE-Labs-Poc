FROM centos:7

ENV LANG=C
ENV PYTHONUNBUFFERED=1

WORKDIR /opt/installer

# The installer is deliberately not stored in Git (it is proprietary and
# approximately 98 MiB). Run fetch_installer.ps1 / fetch_installer.sh first.
COPY vendor/ManageEngine_ApplicationsManager_64bit.bin /opt/installer/
COPY installer-answers.txt /opt/installer/
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
COPY pty_driver.py /usr/local/bin/pty_driver.py
COPY seed.sql /opt/lab/seed.sql
COPY poc/payload/pg_exec.so /opt/lab/pg_exec.so

RUN chmod +x \
      /opt/installer/ManageEngine_ApplicationsManager_64bit.bin \
      /usr/local/bin/entrypoint.sh \
      /usr/local/bin/pty_driver.py

VOLUME ["/opt/ME"]
EXPOSE 8443 9090

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
