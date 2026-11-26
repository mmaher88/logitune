#include <gtest/gtest.h>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QUuid>
#include <QElapsedTimer>
#include <QLocalSocket>
#include <QFile>
#include <QProcess>
#include <QProcessEnvironment>

#include "SingleInstance.h"

TEST(SingleInstanceTest, SecondaryRequestsShowAndExitsSuccessfully)
{
    QTemporaryDir dir;
    ASSERT_TRUE(dir.isValid());
    const QString serverName = "logitune-test-" + QUuid::createUuid().toString(QUuid::WithoutBraces);
    logitune::SingleInstance primary(dir.filePath("instance.lock"), serverName);
    ASSERT_FALSE(primary.start().has_value());
    QSignalSpy shown(&primary, &logitune::SingleInstance::showRequested);

    logitune::SingleInstance secondary(dir.filePath("instance.lock"), serverName);
    const auto exitCode = secondary.start();
    ASSERT_TRUE(exitCode.has_value());
    EXPECT_EQ(*exitCode, 0);
    ASSERT_TRUE(shown.wait(2000));
    EXPECT_EQ(shown.count(), 1);
}

TEST(SingleInstanceTest, SecondaryRequestsQuitAndExitsSuccessfully)
{
    QTemporaryDir dir;
    ASSERT_TRUE(dir.isValid());
    const QString serverName = "logitune-test-" + QUuid::createUuid().toString(QUuid::WithoutBraces);
    logitune::SingleInstance primary(dir.filePath("instance.lock"), serverName);
    ASSERT_FALSE(primary.start().has_value());
    QSignalSpy quit(&primary, &logitune::SingleInstance::quitRequested);
    QSignalSpy shown(&primary, &logitune::SingleInstance::showRequested);

    logitune::SingleInstance secondary(dir.filePath("instance.lock"), serverName);
    const auto exitCode = secondary.start(logitune::SingleInstance::Command::Quit);
    ASSERT_TRUE(exitCode.has_value());
    EXPECT_EQ(*exitCode, 0);
    ASSERT_TRUE(quit.wait(2000));
    EXPECT_EQ(quit.count(), 1);
    EXPECT_EQ(shown.count(), 0);
}

TEST(SingleInstanceTest, QuitWithoutPrimaryExitsSuccessfullyWithoutStartingServer)
{
    QTemporaryDir dir;
    ASSERT_TRUE(dir.isValid());
    const QString serverName = "logitune-test-" + QUuid::createUuid().toString(QUuid::WithoutBraces);
    logitune::SingleInstance instance(dir.filePath("instance.lock"), serverName);

    const auto exitCode = instance.start(logitune::SingleInstance::Command::Quit);
    ASSERT_TRUE(exitCode.has_value());
    EXPECT_EQ(*exitCode, 0);
    QLocalSocket socket;
    socket.connectToServer(serverName);
    EXPECT_FALSE(socket.waitForConnected(100));
    EXPECT_FALSE(QFile::exists(dir.filePath("instance.lock")));
}

TEST(SingleInstanceTest, QuitCommandLineWithoutPrimaryDoesNotStartApplication)
{
    QTemporaryDir runtime;
    ASSERT_TRUE(runtime.isValid());
    QProcess process;
    auto environment = QProcessEnvironment::systemEnvironment();
    environment.insert("QT_QPA_PLATFORM", "offscreen");
    environment.insert("XDG_RUNTIME_DIR", runtime.path());
    process.setProcessEnvironment(environment);
    process.start(QStringLiteral(LOGITUNE_BINARY), {"--quit"});
    ASSERT_TRUE(process.waitForFinished(5000));
    EXPECT_EQ(process.exitStatus(), QProcess::NormalExit);
    EXPECT_EQ(process.exitCode(), 0) << process.readAllStandardError().constData();
    EXPECT_FALSE(QFile::exists(runtime.filePath("logitune.lock")));
    EXPECT_FALSE(QFile::exists(runtime.filePath("logitune")));
}

TEST(SingleInstanceTest, NoneWithPrimaryExitsSuccessfullyWithoutShowing)
{
    QTemporaryDir dir;
    ASSERT_TRUE(dir.isValid());
    const QString serverName = "logitune-test-" + QUuid::createUuid().toString(QUuid::WithoutBraces);
    logitune::SingleInstance primary(dir.filePath("instance.lock"), serverName);
    ASSERT_FALSE(primary.start().has_value());
    QSignalSpy shown(&primary, &logitune::SingleInstance::showRequested);

    logitune::SingleInstance secondary(dir.filePath("instance.lock"), serverName);
    const auto exitCode = secondary.start(logitune::SingleInstance::Command::None);
    ASSERT_TRUE(exitCode.has_value());
    EXPECT_EQ(*exitCode, 0);
    EXPECT_FALSE(shown.wait(300));
}

TEST(SingleInstanceTest, UnusableLockPathFailsWithoutWaitingForPrimary)
{
    QTemporaryDir dir;
    ASSERT_TRUE(dir.isValid());
    logitune::SingleInstance instance(dir.filePath("missing/instance.lock"),
                                      dir.filePath("instance.sock"));
    QElapsedTimer timer;
    timer.start();
    const auto exitCode = instance.start();
    ASSERT_TRUE(exitCode.has_value());
    EXPECT_EQ(*exitCode, 1);
    EXPECT_LT(timer.elapsed(), 1000);
}

TEST(SingleInstanceTest, ListenFailureKeepsRunningLockOnly)
{
    QTemporaryDir dir;
    ASSERT_TRUE(dir.isValid());
    logitune::SingleInstance instance(dir.filePath("instance.lock"),
                                      dir.filePath("missing/instance.sock"));
    EXPECT_FALSE(instance.start().has_value());
    EXPECT_TRUE(QFile::exists(dir.filePath("instance.lock")));
}
