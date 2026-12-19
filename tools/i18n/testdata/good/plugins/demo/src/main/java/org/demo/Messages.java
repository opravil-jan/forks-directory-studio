// Test fixture for tools/i18n/CheckMessages.java (Apache License 2.0).
package org.demo;

import org.eclipse.osgi.util.NLS;

public class Messages extends NLS
{
    private static final String BUNDLE_NAME = "org.demo.messages"; //$NON-NLS-1$

    public static String copy_n_of_s;
    public static String multi_line;

    static
    {
        NLS.initializeMessages( BUNDLE_NAME, Messages.class );
    }
}
