/*
 *  Licensed to the Apache Software Foundation (ASF) under one
 *  or more contributor license agreements.  See the NOTICE file
 *  distributed with this work for additional information
 *  regarding copyright ownership.  The ASF licenses this file
 *  to you under the Apache License, Version 2.0 (the
 *  "License"); you may not use this file except in compliance
 *  with the License.  You may obtain a copy of the License at
 *
 *    https://www.apache.org/licenses/LICENSE-2.0
 *
 *  Unless required by applicable law or agreed to in writing,
 *  software distributed under the License is distributed on an
 *  "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
 *  KIND, either express or implied.  See the License for the
 *  specific language governing permissions and limitations
 *  under the License.
 *
 */

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.FileVisitResult;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.SimpleFileVisitor;
import java.nio.file.attribute.BasicFileAttributes;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Properties;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.regex.Matcher;
import java.util.regex.Pattern;


/**
 * Checks the translation files of the Studio plugins. Run it from the repository root:
 * {@code java tools/i18n/CheckMessages.java .}
 * <p>
 * Each finding is printed as {@code <path>: <rule>: <detail>}. The exit code is 1 if there is a
 * finding, 0 otherwise. Rules:
 * <ul>
 * <li>placeholder: a translated text uses other {n} placeholders than the English text.</li>
 * <li>stale-key: a translation has a key that the English file does not have.</li>
 * <li>encoding: a file that Eclipse reads as ISO-8859-1 (plugin*.properties, NLS message
 * bundles) contains a non-ASCII byte. Such characters must be written as \\uXXXX. Files read by
 * ResourceBundle are read as UTF-8 since Java 9 and may contain UTF-8.</li>
 * <li>syntax: a properties file cannot be parsed, for example because of a malformed \\uXXXX
 * escape. Eclipse then cannot load the file at all.</li>
 * <li>plugin-key: plugin.xml uses a %key that plugin.properties does not define.</li>
 * <li>messages-key: Messages.getString("key") uses a key that messages.properties in the same
 * directory does not define.</li>
 * </ul>
 * Missing translations are not reported: they fall back to English.
 */
public class CheckMessages
{
    private static final Pattern PROPERTIES_NAME = Pattern.compile( "(.+?)(?:_([a-z]{2}(?:_[A-Z]{2})?))?\\.properties" );
    private static final Pattern PLACEHOLDER = Pattern.compile( "\\{(\\d+)(?:,[^}]*)?\\}" );
    private static final Pattern BUNDLE_NAME = Pattern.compile( "BUNDLE_NAME\\s*=\\s*\"([^\"]+)\"" );
    private static final Pattern PLUGIN_XML_KEY = Pattern.compile( "\"%([^\"\\s]+)\"" );
    private static final Pattern GET_STRING = Pattern.compile( "Messages\\.getString\\(\\s*\"([^\"]+)\"\\s*\\)" );

    private final Path root;
    /** Properties files by directory, base name and language ("" for English). */
    private final Map<Path, Map<String, Map<String, Path>>> bundles = new TreeMap<>();
    private final List<Path> javaFiles = new ArrayList<>();
    private final List<Path> pluginXmls = new ArrayList<>();
    /** Directory + "/" + base name of every NLS message bundle. */
    private final Set<String> nlsBundles = new HashSet<>();
    private final Set<String> findings = new TreeSet<>();


    private CheckMessages( Path root )
    {
        this.root = root;
    }


    public static void main( String[] args ) throws IOException
    {
        Path root = Paths.get( args.length > 0 ? args[0] : "." ).toAbsolutePath().normalize();
        CheckMessages check = new CheckMessages( root );
        check.collect();
        check.checkBundles();
        check.checkPluginXmls();
        check.checkJavaFiles();
        check.findings.forEach( System.out::println );
        System.exit( check.findings.isEmpty() ? 0 : 1 );
    }


    private void collect() throws IOException
    {
        Files.walkFileTree( root, new SimpleFileVisitor<Path>()
        {
            @Override
            public FileVisitResult preVisitDirectory( Path dir, BasicFileAttributes attrs )
            {
                String name = dir.getFileName() == null ? "" : dir.getFileName().toString();
                boolean skip = !dir.equals( root )
                    && ( name.startsWith( "." ) || name.equals( "target" ) || name.equals( "testdata" ) );
                return skip ? FileVisitResult.SKIP_SUBTREE : FileVisitResult.CONTINUE;
            }


            @Override
            public FileVisitResult visitFile( Path file, BasicFileAttributes attrs )
            {
                String name = file.getFileName().toString();
                Matcher m = PROPERTIES_NAME.matcher( name );
                if ( m.matches() )
                {
                    String language = m.group( 2 ) == null ? "" : m.group( 2 );
                    bundles.computeIfAbsent( file.getParent(), d -> new TreeMap<>() )
                        .computeIfAbsent( m.group( 1 ), b -> new TreeMap<>() ).put( language, file );
                }
                else if ( name.endsWith( ".java" ) )
                {
                    javaFiles.add( file );
                }
                else if ( name.equals( "plugin.xml" ) )
                {
                    pluginXmls.add( file );
                }
                return FileVisitResult.CONTINUE;
            }
        } );

        for ( Path java : javaFiles )
        {
            String source = read( java );
            if ( source.contains( "initializeMessages" ) )
            {
                Matcher m = BUNDLE_NAME.matcher( source );
                while ( m.find() )
                {
                    String bundle = m.group( 1 );
                    nlsBundles.add( java.getParent() + "/" + bundle.substring( bundle.lastIndexOf( '.' ) + 1 ) );
                }
            }
        }
    }


    private void checkBundles() throws IOException
    {
        for ( Map.Entry<Path, Map<String, Map<String, Path>>> dir : bundles.entrySet() )
        {
            for ( Map.Entry<String, Map<String, Path>> bundle : dir.getValue().entrySet() )
            {
                boolean readAsLatin1 = bundle.getKey().equals( "plugin" )
                    || dir.getKey().endsWith( Paths.get( "OSGI-INF", "l10n" ) )
                    || nlsBundles.contains( dir.getKey() + "/" + bundle.getKey() );
                Path basePath = bundle.getValue().get( "" );
                Properties base = basePath == null ? null : load( basePath );

                for ( Map.Entry<String, Path> language : bundle.getValue().entrySet() )
                {
                    Path file = language.getValue();
                    if ( readAsLatin1 )
                    {
                        checkAscii( file );
                    }
                    if ( base == null || language.getKey().isEmpty() )
                    {
                        continue;
                    }
                    Properties translation = load( file );
                    if ( translation == null )
                    {
                        continue;
                    }
                    for ( String key : translation.stringPropertyNames() )
                    {
                        if ( !base.containsKey( key ) )
                        {
                            report( file, "stale-key", key );
                        }
                        else
                        {
                            String expected = placeholders( base.getProperty( key ) );
                            String actual = placeholders( translation.getProperty( key ) );
                            if ( !expected.equals( actual ) )
                            {
                                report( file, "placeholder", key + ": base " + expected + ", translation " + actual );
                            }
                        }
                    }
                }
            }
        }
    }


    private void checkPluginXmls() throws IOException
    {
        for ( Path xml : pluginXmls )
        {
            Path propertiesPath = xml.resolveSibling( "plugin.properties" );
            Properties properties = Files.exists( propertiesPath ) ? load( propertiesPath ) : new Properties();
            if ( properties == null )
            {
                continue;
            }
            Matcher m = PLUGIN_XML_KEY.matcher( read( xml ) );
            while ( m.find() )
            {
                if ( !properties.containsKey( m.group( 1 ) ) )
                {
                    report( xml, "plugin-key", "%" + m.group( 1 ) );
                }
            }
        }
    }


    private void checkJavaFiles() throws IOException
    {
        for ( Path java : javaFiles )
        {
            Path propertiesPath = java.resolveSibling( "messages.properties" );
            if ( !Files.exists( propertiesPath ) )
            {
                // The class uses a Messages class from another package.
                continue;
            }
            Properties properties = load( propertiesPath );
            if ( properties == null )
            {
                continue;
            }
            Matcher m = GET_STRING.matcher( stripComments( read( java ) ) );
            while ( m.find() )
            {
                if ( !properties.containsKey( m.group( 1 ) ) )
                {
                    report( java, "messages-key", m.group( 1 ) );
                }
            }
        }
    }


    private void checkAscii( Path file ) throws IOException
    {
        byte[] bytes = Files.readAllBytes( file );
        int line = 1;
        for ( byte b : bytes )
        {
            if ( b == '\n' )
            {
                line++;
            }
            else if ( b < 0 )
            {
                report( file, "encoding", "line " + line + ": non-ASCII byte in a file read as ISO-8859-1" );
                return;
            }
        }
    }


    /**
     * Returns the source without // and /* comments, keeping string and character literals.
     */
    static String stripComments( String source )
    {
        StringBuilder out = new StringBuilder( source.length() );
        int i = 0;
        while ( i < source.length() )
        {
            char c = source.charAt( i );
            if ( c == '"' || c == '\'' )
            {
                int end = i + 1;
                while ( end < source.length() && source.charAt( end ) != c )
                {
                    end += source.charAt( end ) == '\\' ? 2 : 1;
                }
                end = Math.min( end + 1, source.length() );
                out.append( source, i, end );
                i = end;
            }
            else if ( source.startsWith( "//", i ) )
            {
                int end = source.indexOf( '\n', i );
                i = end < 0 ? source.length() : end;
            }
            else if ( source.startsWith( "/*", i ) )
            {
                int end = source.indexOf( "*/", i + 2 );
                i = end < 0 ? source.length() : end + 2;
                out.append( ' ' );
            }
            else
            {
                out.append( c );
                i++;
            }
        }
        return out.toString();
    }


    private static String placeholders( String text )
    {
        Set<Integer> indices = new TreeSet<>();
        Matcher m = PLACEHOLDER.matcher( text );
        while ( m.find() )
        {
            indices.add( Integer.valueOf( m.group( 1 ) ) );
        }
        if ( indices.isEmpty() )
        {
            return "none";
        }
        StringBuilder sb = new StringBuilder();
        for ( Integer index : indices )
        {
            sb.append( sb.length() == 0 ? "" : " " ).append( '{' ).append( index ).append( '}' );
        }
        return sb.toString();
    }


    /**
     * Loads a properties file the way Eclipse and ResourceBundle parse it, as ISO-8859-1. Returns null
     * and reports a syntax finding if the file cannot be parsed.
     */
    private Properties load( Path file ) throws IOException
    {
        Properties properties = new Properties();
        try ( InputStream in = Files.newInputStream( file ) )
        {
            properties.load( in );
        }
        catch ( IllegalArgumentException e )
        {
            report( file, "syntax", e.getMessage() );
            return null;
        }
        return properties;
    }


    private static String read( Path file ) throws IOException
    {
        return new String( Files.readAllBytes( file ), StandardCharsets.ISO_8859_1 );
    }


    private void report( Path file, String rule, String detail )
    {
        String path = root.relativize( file ).toString().replace( '\\', '/' );
        findings.add( path + ": " + rule + ": " + detail );
    }
}
