scalaVersion := "2.12.18"
libraryDependencies ++= Seq(
  "org.ergoplatform" %% "ergo-appkit" % "5.0.1",
  "com.squareup.okhttp3" % "mockwebserver" % "3.12.0",
  "com.lihaoyi" %% "ujson" % "1.6.0",
  "org.scalatest" %% "scalatest" % "3.2.15" % Test
)
resolvers ++= Seq("Sonatype Releases" at "https://s01.oss.sonatype.org/content/repositories/releases")
