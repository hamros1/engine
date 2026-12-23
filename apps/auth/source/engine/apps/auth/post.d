/// Until there is somebody who sends mail, each one is a file that only this user can read.
module engine.apps.auth.post;

import engine.auth : Mail;
import engine.platform.securefiles : writePrivateText;
import std.format : format;
import std.path : buildPath;

final class Post
{
    private const string folder;
    private uint count;

    this(string folder)
    {
        this.folder = folder;
    }

    void send(const Mail mail)
    {
        import std.datetime.systime : Clock;

        const now = Clock.currTime;
        const name = format!"%04d-%02d-%02d-%02d%02d%02d-%03d.txt"(now.year, now.month, now.day, now.hour, now.minute, now.second, ++count);
        writePrivateText(buildPath(folder, name), format!"To: %s\nSubject: %s\n\n%s"(mail.to, mail.title, mail.text));
    }
}
