# syntax=docker/dockerfile:1

# Runs the unit tests: pod-build bookshelf-test --file docker/test.Dockerfile --no-push
FROM mcr.microsoft.com/dotnet/sdk:10.0.405@sha256:75e4e163eab3277548a21815b44d3ac4aef3ecfd86150ab7543ba9074555dc2e AS test
ENV DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1 \
    NUGET_PACKAGES=/nuget
RUN apt-get update && apt-get install -y --no-install-recommends libsqlite3-0 && \
    useradd -m -u 1234 tester && mkdir /src && chown tester /src
USER tester
WORKDIR /src
COPY --chown=tester .editorconfig build.sh test.sh LICENSE.md ./
COPY --chown=tester distribution distribution
COPY --chown=tester Logo Logo
COPY --chown=tester src src
RUN --mount=type=cache,target=/nuget,id=bookshelf-nuget-test10,uid=1234,gid=1234 \
    ./build.sh --backend -f net10.0 -r linux-x64
ARG TEST_RUN=1
# Same filter as "test.sh Linux Unit", one result file per assembly
RUN cp _output/net10.0/linux-x64/publish/Readarr _tests/net10.0/linux-x64/ && \
    find _tests -name Readarr.Test.Dummy -exec chmod a+x {} + && \
    mkdir -p _tests/bin results ~/.config/Readarr && \
    cp _output/net10.0/linux-x64/publish/Readarr _tests/bin/ && \
    for t in Api Common Core Host Libraries Mono Update; do \
    dotnet test "_tests/net10.0/linux-x64/Readarr.$t.Test.dll" \
    --filter "Category!=ManualTest&Category!=WINDOWS&Category!=IntegrationTest&Category!=AutomationTest" \
    --logger "nunit;LogFilePath=/src/results/$t.xml" > "results/$t.log" 2>&1 || true; \
    grep -hE "^ *Failed |^(Passed|Failed)! " "results/$t.log" || true; \
    done

FROM scratch AS results
COPY --from=test /src/results /
